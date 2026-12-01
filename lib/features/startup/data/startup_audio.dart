import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../core/document/domain/project.dart';
import '../../../core/media/audio_source.dart';

class StartupAudio {
  bool _started = false, _disposed = false;
  AudioPlayer? _player;
  Future<void>? _pending;

  Future<void> playOnce() {
    if (_started || _disposed) return Future.value();
    _started = true;
    return _pending = _play();
  }

  Future<void> _play() async {
    try {
      final data = await rootBundle.load('assets/sounds/startup-basmala.mp3');
      final source = await prepareAudioSource(
        AudioClip(
          name: 'startup-basmala.mp3',
          data: base64Encode(
            data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          ),
        ),
      );
      if (_disposed) return;
      final player = _player = AudioPlayer();
      await player.setReleaseMode(ReleaseMode.release);
      await player.setSource(source);
      await player.setVolume(.65);
      if (!_disposed) await player.resume();
    } catch (error) {
      // An optional opening sound must never prevent launching the editor.
      debugPrint('Opening audio unavailable: $error');
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    await _pending;
    await _player?.dispose();
    _player = null;
  }
}
