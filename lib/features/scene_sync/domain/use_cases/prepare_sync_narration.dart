import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show compute;

import '../../../../core/document/domain/project.dart';
import '../../../../core/document/domain/scene_audio_rules.dart';
import '../../../../core/media/audio_file_reader.dart' show SceneAudioFile;
import '../../../../core/media/waveform_cubit.dart';
import '../contracts/speech_engine.dart';
import '../sync_document.dart';

/// Borrows the session's waveform cache. A cancelled step returns null
/// without starting the next read, decode, or speech request.
class PrepareSyncNarration {
  const PrepareSyncNarration(this.waveforms, this.isCurrent);
  final WaveformRepository waveforms;
  final bool Function() isCurrent;

  Future<List<SceneAudioClip>?> append(
    SceneAudioFile file,
    List<SceneAudioClip> existing,
  ) async {
    final bytes = existing.fold<int>(
      0,
      (n, c) => n + c.clip.data.length * 3 ~/ 4,
    );
    if (bytes + (file.size ?? 0) > maxSceneAudioBytes) {
      throw const FormatException('Audio is too large.');
    }
    final data = await file.read();
    if (!isCurrent()) return null;
    if (bytes + data.length > maxSceneAudioBytes) {
      throw const FormatException('Audio is too large.');
    }
    final encoded = await compute(base64Encode, data);
    if (!isCurrent()) return null;
    final duration = (await waveforms.load(encoded)).duration;
    if (!isCurrent()) return null;
    final end = existing.fold<double>(
      0,
      (v, c) => math.max(v, c.start + c.duration),
    );
    final clip = SceneAudioClip(
      id: newId(),
      clip: AudioClip(name: file.name, data: encoded),
      start: end,
      sourceDuration: duration,
    );
    final clips = [...existing, clip];
    final error = validateSceneAudio(clips);
    if (error != null) throw FormatException(error);

    return clips;
  }

  Future<List<SceneAudioClip>?> resolveDurations(
    List<SceneAudioClip> existing,
  ) async {
    // Decode legacy durations using the existing shared waveform repository.
    final clips = <SceneAudioClip>[];
    for (final c in existing) {
      final duration = c.sourceDuration > 0
          ? c.sourceDuration
          : (await waveforms.load(c.clip.data)).duration;
      if (!isCurrent()) return null;
      clips.add(
        SceneAudioClip(
          id: c.id,
          clip: c.clip,
          start: c.start,
          sourceDuration: duration,
        ),
      );
    }
    final audioError = validateSceneAudio(clips);
    if (audioError != null) throw FormatException(audioError);

    return clips;
  }

  Future<SpeechTranscript?> transcribe(
    List<SceneAudioClip> clips, {
    required SpeechTimingEngine speech,
    required String language,
    required String vocabulary,
  }) async {
    final transcripts = <SpeechTranscript>[];
    for (final clip in clips) {
      transcripts.add(
        await speech.analyze(clip, language: language, vocabulary: vocabulary),
      );
      if (!isCurrent()) return null;
    }
    final words = transcripts.expand((t) => t.words).toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    return SpeechTranscript(
      words: words,
      engine: speech.identity,
      fingerprint: transcripts.map((t) => t.fingerprint).join(':'),
    );
  }
}
