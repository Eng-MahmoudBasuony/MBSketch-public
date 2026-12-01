import 'dart:math' as math;

import '../../../core/document/domain/project.dart';
import 'sync_document.dart';

/// Resolve the draft to ordinary persisted graphics. Committed graphic order is
/// still the single source of reveal/layer order; no alternate playback engine.
Scene composeSyncedScene({
  required Scene source,
  required SyncSchedule schedule,
  required SpeechTranscript transcript,
  required String script,
  required Map<String, Graphic> emphasisGraphics,
  List<ElementSpeechLink> links = const [],
  List<SceneAudioClip>? audioClips,
  double minEntranceSeconds = 0,
  String? semanticIdentity,
  String language = 'auto',
}) {
  if (!schedule.valid) {
    throw const FormatException(
      'Resolve synchronization conflicts before applying.',
    );
  }
  final original = {
    for (final g in source.graphics)
      if (!g.visible ||
          g.sourceJson[graphicSyncKey] is! Map ||
          (g.sourceJson[graphicSyncKey] as Map)['generated'] != true)
        g.id: g,
  };
  final revealIds = schedule.cues
      .where((c) => !c.isEmphasis)
      .map((c) => c.id)
      .toList();
  final visibleIds = original.values
      .where((g) => g.visible)
      .map((g) => g.id)
      .toSet();
  if (revealIds.toSet().length != revealIds.length ||
      revealIds.length != visibleIds.length ||
      !visibleIds.containsAll(revealIds)) {
    throw const FormatException('Invalid scene synchronization plan.');
  }
  final scheduled = <Graphic>[];
  var cursor = 0.0;
  final ids = <String>{};
  for (final cue in schedule.cues) {
    if (cue.isEmphasis && cue.emphasis == SyncEmphasis.none) continue;
    if (!ids.add(cue.id) ||
        !cue.start.isFinite ||
        !cue.duration.isFinite ||
        cue.duration < 0 ||
        cue.start < cursor - syncTimeTolerance) {
      throw const FormatException(
        'A pinned time overlaps another pen movement.',
      );
    }
    final g = cue.isEmphasis ? emphasisGraphics[cue.id] : original[cue.id];
    if (g == null) {
      throw const FormatException('An emphasis overlaps nearby artwork.');
    }
    scheduled.add(
      g.copyWith(
        delay: math.max(0.0, cue.start - cursor),
        duration: cue.duration,
        sourceJson: freezeSource({
          ...g.sourceJson,
          graphicSyncKey: {
            if (g.sourceJson[graphicSyncKey] is Map)
              ...Map<String, dynamic>.from(g.sourceJson[graphicSyncKey] as Map),
            'version': syncFormatVersion,
            'generated': cue.isEmphasis,
            'targetId': cue.graphicId,
            'cue': cue.toJson(),
          },
        }),
      ),
    );
    cursor = cue.end;
  }
  // Hidden elements retain their slots in the committed sequence. Accents occupy their scheduled teaching beat, which may follow later
  // reveals; remaining originals are retained once.
  final output = [...scheduled];
  for (final entry in source.graphics.indexed) {
    if (!entry.$2.visible && original.containsKey(entry.$2.id)) {
      output.insert(math.min(entry.$1, output.length), entry.$2);
    }
  }
  final clips = audioClips ?? source.audioClips;
  final audioEnd = clips.fold<double>(
    0,
    (v, c) => math.max(v, c.start + c.duration),
  );
  final cameraEnd = source.cameras.fold<double>(
    0,
    (v, c) => math.max(v, c.end),
  );
  final oldDrawingEnd = source.graphics
      .where((g) => g.visible)
      .fold<double>(
        0,
        (v, g) => v + g.delay + math.max(minEntranceSeconds, g.duration),
      );
  final oldSceneEnd = math.max(oldDrawingEnd, cameraEnd) + source.holdDuration;
  // Preserve the scene boundary, including any intentional still time after
  // narration. A hold that previously filled the narration is not added twice.
  final targetEnd = math.max(oldSceneEnd, audioEnd);
  return source.copyWith(
    graphics: output,
    audioClips: clips,
    holdDuration: math.max(0.0, targetEnd - math.max(cursor, cameraEnd)),
    sourceJson: freezeSource({
      ...source.sourceJson,
      sceneSyncKey: {
        'version': syncFormatVersion,
        'script': script,
        'language': language,
        'semanticIdentity': ?semanticIdentity,
        'transcript': transcript.toJson(),
        'cues': schedule.cues.map((c) => c.toJson()).toList(),
        'links': links.map((l) => l.toJson()).toList(),
      },
    }),
  );
}

/// Pure final commit guard shared by all future synchronization input methods.
bool validSyncCommit(Scene source, Scene next) {
  Map<String, double> starts(Scene s) {
    final values = <String, double>{};
    var cursor = 0.0;
    for (final g in s.graphics.where((g) => g.visible)) {
      values[g.id] = cursor + g.delay;
      cursor += g.delay + g.duration;
    }
    return values;
  }

  final beforeStarts = starts(source), afterStarts = starts(next);
  if (source.id != next.id ||
      source.name != next.name ||
      next.graphics.map((g) => g.id).toSet().length != next.graphics.length) {
    return false;
  }
  final byId = {for (final g in next.graphics) g.id: g};
  final groupPositions = <String, int>{};
  for (final g in source.graphics) {
    if (g.sourceJson[graphicSyncKey] is Map &&
        (g.sourceJson[graphicSyncKey] as Map)['generated'] == true) {
      if (!g.visible &&
          (byId[g.id] == null ||
              !sameSyncData(g.toJson(), byId[g.id]!.toJson()))) {
        return false;
      }
      if (g.locked) {
        final candidate = byId[g.id];
        if (candidate == null ||
            g.duration != candidate.duration ||
            ((beforeStarts[g.id] ?? 0) - (afterStarts[g.id] ?? 0)).abs() >
                syncTimeTolerance) {
          return false;
        }
        final before = g.toJson()
          ..remove('Delay')
          ..remove(graphicSyncKey);
        final after = candidate.toJson()
          ..remove('Delay')
          ..remove(graphicSyncKey);
        if (!sameSyncData(before, after)) return false;
        final prior = g.sourceJson[graphicSyncKey] as Map;
        final current = candidate.sourceJson[graphicSyncKey];
        if (current is! Map ||
            prior['cue'] is! Map ||
            current['cue'] is! Map ||
            (prior['cue'] as Map)['emphasis'] !=
                (current['cue'] as Map)['emphasis']) {
          return false;
        }
      }
      continue;
    }
    final candidate = byId[g.id];
    if (candidate == null) return false;
    final before = g.toJson()
      ..remove('Duration')
      ..remove('Delay')
      ..remove(graphicSyncKey);
    final after = candidate.toJson()
      ..remove('Duration')
      ..remove('Delay')
      ..remove(graphicSyncKey);
    if (!_sameJson(before, after)) return false;
    if (g.locked &&
        (g.duration != candidate.duration ||
            ((beforeStarts[g.id] ?? 0) - (afterStarts[g.id] ?? 0)).abs() >
                syncTimeTolerance)) {
      return false;
    }
    if (g.groupId != null) {
      final position = next.graphics.indexWhere((v) => v.id == g.id);
      if (position < (groupPositions[g.groupId] ?? -1)) return false;
      groupPositions[g.groupId!] = position;
    }
  }
  if (!_sameJson(
    source.cameras.map((c) => c.toJson()).toList(),
    next.cameras.map((c) => c.toJson()).toList(),
  )) {
    return false;
  }
  for (final g in next.graphics) {
    if (source.graphics.any((old) => old.id == g.id)) continue;
    final metadata = g.sourceJson[graphicSyncKey];
    if (metadata is! Map ||
        metadata['generated'] != true ||
        !source.graphics.any(
          (old) => old.id == metadata['targetId'] && old.visible && !old.locked,
        )) {
      return false;
    }
  }
  return true;
}

bool sameSyncData(Object? a, Object? b) {
  if (identical(a, b)) return true;
  if (a is Map && b is Map) {
    return a.length == b.length &&
        a.keys.every(
          (key) => b.containsKey(key) && sameSyncData(a[key], b[key]),
        );
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!sameSyncData(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}

bool _sameJson(Object a, Object b) => sameSyncData(a, b);
