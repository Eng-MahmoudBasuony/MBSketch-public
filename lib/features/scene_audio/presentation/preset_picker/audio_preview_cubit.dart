import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';
import '../../application/ports/audio_preview_playback.dart';
import 'audio_preview_state.dart';

export 'audio_preview_state.dart';

class AudioPreviewCubit extends Cubit<AudioPreviewState> {
  AudioPreviewCubit({required this.readPreset, required this.createPlayback})
    : super(const AudioPreviewState());
  final Future<AudioClip> Function(String id) readPreset;
  final AudioPreviewPlayback Function() createPlayback;
  AudioPreviewPlayback? _player;
  StreamSubscription<void>? _complete;
  Future<void> _pending = Future.value();
  int _generation = 0;
  bool _closing = false;

  void toggle(String id) {
    if (_closing) return;
    final generation = ++_generation;
    final stop = state.id == id;
    emit(AudioPreviewState(id: stop ? null : id, loading: !stop));
    _pending = _pending.then((_) async {
      try {
        await _player?.stop();
        if (_closing || generation != _generation || stop) return;
        final clip = await readPreset(id);
        if (_closing || generation != _generation) return;
        if (_player == null) {
          _player = createPlayback();
          _complete = _player!.completed.listen((_) {
            if (!_closing && !state.loading) emit(const AudioPreviewState());
          });
        }
        await _player!.prepare(clip);
        if (_closing || generation != _generation) return;
        await _player!.resume();
        if (!_closing && generation == _generation) {
          emit(AudioPreviewState(id: id));
        }
      } catch (_) {
        if (!_closing && generation == _generation) {
          emit(const AudioPreviewState(error: true));
        }
      }
    });
  }

  @override
  Future<void> close() async {
    if (_closing) return;
    _closing = true;
    ++_generation;
    await _pending;
    await _complete?.cancel();
    await _player?.dispose();
    return super.close();
  }
}
