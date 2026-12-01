import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../document/domain/project.dart';
import '../../document/domain/scene_audio_rules.dart';
import 'waveform_cubit.dart';

class SceneAudioFile {
  const SceneAudioFile(this.name, this.read, {this.size});
  final String name;
  final int? size;
  final Future<Uint8List> Function() read;
}

/// Borrows the existing waveform cache. Encoded source creation uses a worker;
/// the importing draft owns cancellation and rejects late results.
class AudioFileReader {
  const AudioFileReader(this.waveforms);
  final WaveformRepository waveforms;

  Future<AudioClip> read(SceneAudioFile file, int existingBytes) async {
    if (existingBytes + (file.size ?? 0) > maxSceneAudioBytes) {
      throw StateError('limit');
    }
    final bytes = await file.read();
    if (existingBytes + bytes.length > maxSceneAudioBytes) {
      throw StateError('limit');
    }
    return AudioClip(name: file.name, data: await compute(base64Encode, bytes));
  }

  Future<double> duration(AudioClip clip) async {
    final duration = (await waveforms.load(clip.data)).duration;
    if (duration <= 0 || !duration.isFinite) throw StateError('duration');
    return duration;
  }
}
