import 'dart:math' as math;

import '../../../../core/document/domain/project.dart';
import '../../../../core/media/waveform_cubit.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../../core/rendering/narrated_hand.dart';
import '../../../../core/rendering/timeline.dart';
import '../../../../core/rendering/voice_clock.dart';
import '../../../scene_sync/domain/contracts/speech_engine.dart';
import '../../../scene_sync/domain/use_cases/prepare_sync_narration.dart';
import '../drawing_style.dart';
import 'narration_order.dart';
import 'narration_services.dart';
import 'narration_validation.dart';
import 'voice_activity.dart';
import 'voice_schedule.dart';
import 'word_alignment.dart';
import 'word_targets.dart';

Future<({Scene scene, Map<String, dynamic> details, double preview})>
syncNarration(
  ScenePlan plan,
  ProjectSettings settings,
  Object? groups,
  bool Function() current, {
  ArtworkStore? store,
  WaveformRepository? repository,
  Object? semantic,
  SpeechTimingEngine Function()? speech,
  VisualMatcher? match,
}) async {
  var scene = plan.scene;
  var layers = plan.graphics;
  final audio = scene.audioClips;
  validateNarration(plan, settings, groups);
  final reorder = semantic is Map && semantic['reorder'] == true;
  if (reorder && groups != null) {
    throw const EditFailure('REORDER_REQUIRES_AUTO_GROUPS');
  }
  Map<String, Object> orderDetails = const {};
  final repo = repository ?? WaveformRepository();
  WordAlignment? alignment;
  final windows = <List<VoiceSpan>>[];
  var audioEnd = 0.0;
  try {
    final preparation = PrepareSyncNarration(repo, current);
    final clips = await preparation.resolveDurations(audio);
    if (clips == null) throw const EditFailure('STALE_CONTEXT');
    clips.sort((a, b) => a.start.compareTo(b.start));
    for (final clip in clips) {
      if (!current()) throw const EditFailure('STALE_CONTEXT');
      final wave = await repo.load(clip.clip.data);
      if (!current()) throw const EditFailure('STALE_CONTEXT');
      final spans = voiceActivity(clip, wave);
      if (spans.isEmpty) throw const EditFailure('NO_VOICE_ACTIVITY');
      windows.add(spans);
      audioEnd = clip.start + clip.duration;
    }
    if (semantic != null) {
      var targets = await WordTargets.load(
        semantic,
        layers,
        preparation,
        clips,
        speech,
        match,
      );
      if (reorder) {
        if (store == null) throw const EditFailure('ARTWORK_REQUIRED');
        final ordered = await NarrationOrder.build(
          plan,
          settings,
          targets,
          store,
          current,
        );
        scene = ordered.plan.scene;
        layers = ordered.plan.graphics;
        orderDetails = ordered.details;
        targets = ordered.targets;
      }
      alignment = WordAlignment(targets);
    }
  } on EditFailure {
    rethrow;
  } catch (_) {
    throw const EditFailure('INVALID_NARRATION');
  }

  final schedule = VoiceSchedule(
    settings.videoRate.fps,
    strokeTiming: alignment?.strokes,
  );
  void add(List<GraphicPlan> group, List<VoiceSpan> spans) {
    if (alignment == null) return schedule.add(group, spans);
    alignment.schedule(schedule, group, spans);
  }

  if (groups is List) {
    var index = 0;
    for (final (i, n) in groups.cast<int>().indexed) {
      add(layers.sublist(index, index + n), windows[i]);
      index += n;
    }
  } else {
    add(layers, windows.expand((w) => w).toList());
  }
  if (alignment != null && alignment.matches.isEmpty) {
    throw const EditFailure("NO_WORD_MATCH");
  }
  final replacements = schedule.replacements.map(
    (id, g) => MapEntry(id, enableNarratedHand(g)),
  );
  final updated = [for (final g in scene.graphics) replacements[g.id] ?? g];
  final end = scene.cameras.fold<double>(
    schedule.cursor,
    (t, c) => math.max(t, c.end),
  );
  final hold = math.max(scene.holdDuration, audioEnd - end);
  if (hold > 3600) throw const EditFailure('NARRATION_TOO_LONG');
  final same =
      identical(scene, plan.scene) &&
      hold == scene.holdDuration &&
      updated.indexed.every((e) => identical(e.$2, scene.graphics[e.$1]));
  return (
    scene: same ? scene : scene.copyWith(graphics: updated, holdDuration: hold),
    details: {
      if (alignment != null) ...{
        'matches': alignment.matches,
        if (alignment.targets.visual.isNotEmpty)
          'visualTargets': alignment.targets.visual.length,
        'unmatchedCount':
            alignment.targets.terms.length - alignment.matches.length,
      },
      ...orderDetails,
      'operation': 'sync_scene_narration',
      'graphicCount': layers.length,
      'clipCount': audio.length,
      'spokenSeconds': schedule.spoken,
      'firstVoiceSeconds': windows.first.first.start,
      'lastVoiceSeconds': schedule.cursor,
      'pauseCount': windows.expand((w) => w).length - 1,
    },
    preview:
        windows.first.first.start +
        (windows.first.first.end - windows.first.first.start) * .6,
  );
}
