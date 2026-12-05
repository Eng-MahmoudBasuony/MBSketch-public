import 'package:audioplayers/audioplayers.dart';

import '../../../core/document/domain/project.dart';
import '../../../core/media/audio_source.dart';
import '../application/ports/audio_preview_playback.dart';

class PlayerAudioPreviewPlayback implements AudioPreviewPlayback {
  PlayerAudioPreviewPlayback() : _player = AudioPlayer();
  final AudioPlayer _player;
  @override
  Stream<void> get completed => _player.onPlayerComplete;
  @override
  Future<void> stop() => _player.stop();
  @override
  Future<void> prepare(AudioClip clip) async {
    final source = await prepareAudioSource(clip);
    await _player.setReleaseMode(ReleaseMode.stop);
    await _player.setSource(source);
    await _player.setVolume(clip.volume);
  }

  @override
  Future<void> resume() => _player.resume();
  @override
  Future<void> dispose() => _player.dispose();
}
