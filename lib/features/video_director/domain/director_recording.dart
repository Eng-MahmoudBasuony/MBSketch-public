import 'dart:math' as math;

import '../../../core/document/domain/project.dart';
import '../../scene_sync/domain/sync_composition.dart';
import '../../scene_sync/domain/sync_document.dart';
import '../../script_studio/domain/studio_document.dart';

class DirectorRecording {
  const DirectorRecording(this.clip, this.transcript);
  final SceneAudioClip clip;
  final SpeechTranscript transcript;
  String get text => transcript.words.map((w) => w.text).join(' ');
  Map<String, dynamic> toJson() => {
    'clip': clip.toJson(),
    'transcript': transcript.toJson(),
  };
  factory DirectorRecording.fromJson(Map<String, dynamic> json) =>
      DirectorRecording(
        SceneAudioClip.fromJson(object(json['clip'])),
        SpeechTranscript.fromJson(object(json['transcript'])),
      );
}

class DirectorAudioScene {
  const DirectorAudioScene(this.clip, this.transcript);
  final SceneAudioClip clip;
  final SpeechTranscript transcript;
}

/// Only newly generated scenes use a recording partition as their boundary.
/// Existing document holds and manual pins remain owned by normal scene sync.
({Scene scene, List<Map<String, Object?>> notes}) fitDirectorRecordingScene(
  Scene scene,
  double end, {
  double minEntranceSeconds = 0,
}) {
  final raw = object(scene.sourceJson[sceneSyncKey]);
  final cues = (raw['cues'] as List)
      .map((value) => SyncCue.fromJson(object(value)))
      .toList();
  final kept = <SyncCue>[];
  final notes = <Map<String, Object?>>[];
  for (final cue in cues) {
    if (cue.end > end + syncTimeTolerance) {
      if (!cue.isEmphasis ||
          cue.pinStart ||
          cue.pinDuration ||
          cue.pinEmphasis) {
        throw const FormatException('Recording boundaries need review');
      }
      notes.add({
        'graphicId': cue.graphicId,
        'message':
            'Optional emphasis omitted to preserve speech synchronization.',
      });
    } else {
      kept.add(cue);
    }
  }
  final composed = composeSyncedScene(
    source: scene,
    schedule: SyncSchedule(kept, const []),
    transcript: SpeechTranscript.fromJson(object(raw['transcript'])),
    script: raw['script'] as String,
    language: raw['language'] as String,
    semanticIdentity: raw['semanticIdentity'] as String?,
    emphasisGraphics: {for (final g in scene.graphics) g.id: g},
    minEntranceSeconds: minEntranceSeconds,
  );
  final drawingEnd = composed.graphics
      .where((g) => g.visible)
      .fold<double>(
        0,
        (cursor, g) =>
            cursor + g.delay + math.max(minEntranceSeconds, g.duration),
      );
  final cameraEnd = composed.cameras.fold<double>(
    0,
    (v, c) => math.max(v, c.end),
  );
  final contentEnd = math.max(drawingEnd, cameraEnd);
  if (!end.isFinite || end <= 0 || contentEnd > end + syncTimeTolerance) {
    throw const FormatException('Recording boundaries need review');
  }
  return (
    scene: composed.copyWith(
      holdDuration: math.max(0, end - contentEnd),
      sourceJson: freezeSource({
        ...composed.sourceJson,
        sceneSyncKey: {
          ...object(composed.sourceJson[sceneSyncKey]),
          'links': raw['links'],
        },
      }),
    ),
    notes: notes,
  );
}

/// Word-derived contiguous trims retain the entire recording, including pauses.
/// Never guess boundaries when the plan has omitted/reordered spoken content.
List<DirectorAudioScene> partitionDirectorRecording(
  DirectorRecording recording,
  List<String> narration,
) {
  final words = recording.transcript.words;
  final tokens = <(String, int)>[];
  for (final entry in words.indexed) {
    for (final token in searchText(
      entry.$2.text,
    ).split(' ').where((t) => t.isNotEmpty)) {
      tokens.add((token, entry.$1));
    }
  }
  var cursor = 0;
  final starts = <int>[];
  for (final scene in narration) {
    final expected = searchText(scene)
        .split(' ')
        .where((t) => t.isNotEmpty)
        .toList();
    if (expected.isEmpty || cursor + expected.length > tokens.length) {
      throw const FormatException('Narration does not match the recording');
    }
    starts.add(tokens[cursor].$2);
    for (final token in expected) {
      if (tokens[cursor++].$1 != token) {
        throw const FormatException('Narration does not match the recording');
      }
    }
  }
  if (cursor != tokens.length || starts.toSet().length != starts.length) {
    throw const FormatException('Narration does not match the recording');
  }
  final result = <DirectorAudioScene>[];
  for (var i = 0; i < starts.length; i++) {
    final endWord = i + 1 < starts.length ? starts[i + 1] : words.length;
    final start = i == 0 ? 0.0 : words[starts[i]].start;
    final end = i + 1 < starts.length
        ? words[endWord].start
        : recording.clip.sourceDuration;
    if (end <= start ||
        end > recording.clip.sourceDuration + syncTimeTolerance ||
        words
            .sublist(starts[i], endWord)
            .any((w) => w.end > end + syncTimeTolerance)) {
      throw const FormatException('Recording boundaries need review');
    }
    result.add(
      DirectorAudioScene(
        SceneAudioClip(
          id: newId(),
          start: 0,
          sourceDuration: recording.clip.sourceDuration,
          clip: AudioClip(
            name: recording.clip.clip.name,
            data: recording.clip.clip.data,
            trimStart: start,
            trimEnd: end,
            volume: recording.clip.clip.volume,
          ),
        ),
        SpeechTranscript(
          engine: recording.transcript.engine,
          fingerprint: '${recording.transcript.fingerprint}:$start:$end',
          words: [
            for (final w in words.sublist(starts[i], endWord))
              SpeechWord(
                w.text,
                (w.start - start).clamp(0, end - start),
                (w.end - start).clamp(0, end - start),
                w.confidence,
              ),
          ],
        ),
      ),
    );
  }
  return List.unmodifiable(result);
}
