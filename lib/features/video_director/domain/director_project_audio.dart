import 'dart:math' as math;

import '../../../core/document/domain/project.dart';
import '../../../core/document/domain/scene_audio_rules.dart';
import '../../../core/rendering/audio_timeline.dart';
import '../../../core/rendering/timeline.dart';
import '../../scene_sync/domain/sync_document.dart';

const directorProjectAudioChanged =
    'Project audio changed. Choose the project audio again.';

/// A read-only selection on the existing scene clock, never a concatenated or
/// re-encoded recording. Source placements remain owned by the document.
class DirectorProjectAudioScene {
  DirectorProjectAudioScene({
    required this.scene,
    required this.start,
    required this.duration,
    required List<SceneAudioClip> clips,
  }) : clips = List.unmodifiable(clips);
  final Scene scene;
  final double start, duration;
  final List<SceneAudioClip> clips;
}

/// Use the preview's audible intervals. A clip crossing a scene boundary must
/// not transcribe unheard material or extend the original scene on generation.
List<DirectorProjectAudioScene> directorProjectAudioScenes(
  ProjectPlan plan, {
  Map<SceneAudioClip, double> sourceDurations = const {},
}) {
  final regions = resolveAudioRegions(plan).where((r) => !r.loop).iterator;
  final result = <DirectorProjectAudioScene>[];
  for (final segment in plan.segments) {
    final clips = <SceneAudioClip>[];
    for (final clip in segment.plan.scene.audioClips) {
      if (clip.start >= segment.plan.duration) continue;
      if (!regions.moveNext()) {
        throw const FormatException('Invalid audio timing.');
      }
      final region = regions.current;
      final sourceDuration = sourceDurations[clip] ?? clip.sourceDuration;
      final sourceEnd = region.trimEnd == null
          ? sourceDuration
          : math.min(sourceDuration, region.trimEnd!);
      final duration = math.min(region.duration, sourceEnd - region.trimStart);
      if (duration <= 0 || clip.clip.volume == 0) continue;
      clips.add(
        SceneAudioClip(
          id: clip.id,
          start: clip.start,
          sourceDuration: sourceDuration,
          clip: AudioClip(
            name: clip.clip.name,
            data: clip.clip.data,
            trimStart: region.trimStart,
            trimEnd: region.trimStart + duration,
            volume: clip.clip.volume,
            drawingOnly: clip.clip.drawingOnly,
            beforeLeveling: clip.clip.beforeLeveling,
          ),
        ),
      );
    }
    clips.sort((a, b) => a.start.compareTo(b.start));
    if (clips.isEmpty) continue;
    final error = validateSceneAudio(clips);
    if (error != null) throw FormatException(error);
    result.add(
      DirectorProjectAudioScene(
        scene: segment.plan.scene,
        start: segment.contentStart,
        duration: segment.plan.duration,
        clips: clips,
      ),
    );
  }
  return List.unmodifiable(result);
}

class DirectorProjectNarration {
  DirectorProjectNarration(this.source, List<SpeechTranscript> transcripts)
    : transcripts = List.unmodifiable(transcripts) {
    if (source.clips.length != transcripts.length ||
        transcripts.any((t) => t.words.isEmpty)) {
      throw const FormatException(
        'Project narration needs a valid transcript.',
      );
    }
    for (var i = 0; i < transcripts.length; i++) {
      final clip = source.clips[i];
      var previous = clip.start;
      for (final word in transcripts[i].words) {
        if (word.text.trim().isEmpty ||
            !word.start.isFinite ||
            !word.end.isFinite ||
            word.start < previous ||
            word.end <= word.start ||
            word.end > clip.start + clip.duration + 1e-6) {
          throw const FormatException(
            'Project narration needs a valid transcript.',
          );
        }
        previous = word.start;
      }
    }
  }
  final DirectorProjectAudioScene source;
  final List<SpeechTranscript> transcripts;
  SpeechTranscript get transcript => SpeechTranscript(
    engine: transcripts.first.engine,
    fingerprint: transcripts.map((t) => t.fingerprint).join(':'),
    words: [for (final t in transcripts) ...t.words],
  );
  String get text => transcript.words.map((w) => w.text).join(' ');
}
