import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../contracts/video_playback.dart';
import '../video_source.dart';

enum VideoPlaybackPhase {
  idle,
  loading,
  paused,
  pausing,
  playing,
  seeking,
  ended,
  failed,
}

class VideoPlaybackState {
  const VideoPlaybackState({
    this.phase = VideoPlaybackPhase.idle,
    this.source,
    this.surface,
    this.frame,
    this.error,
  });
  final VideoPlaybackPhase phase;
  final VideoSource? source;
  final VideoPlaybackSurface? surface;
  final PresentedVideoFrame? frame;
  final Object? error;
  Duration get position => phase == VideoPlaybackPhase.ended
      ? source!.duration
      : frame?.clockTime ?? Duration.zero;
}

/// Owns playback state and one subscription; the route owns the borrowed player.
/// Only displayed-frame packets advance annotation rendering. Analysis, document
/// mutation, asset loading and tracking preparation are absent from frame events.
class VideoPlaybackCubit extends Cubit<VideoPlaybackState> {
  VideoPlaybackCubit(this.player) : super(const VideoPlaybackState()) {
    _subscription = player.events.listen(_onEvent, onError: _onError);
  }
  final VideoPlayback player;
  late final StreamSubscription<VideoPlaybackEvent> _subscription;
  int _generation = 0;
  int _lastSerial = -1;

  Future<void> load(
    VideoSource source, {
    double originalVolume = 1,
    String? preparedAudioPath,
  }) async {
    final token = ++_generation;
    _lastSerial = -1;
    emit(VideoPlaybackState(phase: VideoPlaybackPhase.loading, source: source));
    try {
      final surface = await player.prepare(
        source,
        preparedAudioPath: preparedAudioPath,
      );
      if (!_current(token)) return;
      await player.setVolume(preparedAudioPath == null ? originalVolume : 1);
      if (!_current(token)) return;
      final frame = await player.seek(source.frameTicks.first);
      if (!_current(token)) return;
      _validateFrame(source, frame);
      _lastSerial = frame.serial;
      emit(
        VideoPlaybackState(
          phase: VideoPlaybackPhase.paused,
          source: source,
          surface: surface,
          frame: frame,
        ),
      );
    } catch (error) {
      if (_current(token)) _onError(error);
    }
  }

  Future<void> seekTo(Duration position) async {
    final source = state.source, surface = state.surface;
    if (source == null ||
        surface == null ||
        position.isNegative ||
        position > source.duration) {
      throw ArgumentError('Invalid video seek.');
    }
    final token = ++_generation;
    emit(
      VideoPlaybackState(
        phase: VideoPlaybackPhase.seeking,
        source: source,
        surface: surface,
        frame: state.frame,
      ),
    );
    try {
      final frame = await player.seek(source.seekTimeAt(position));
      if (!_current(token)) return;
      _validateFrame(source, frame);
      _lastSerial = frame.serial;
      emit(
        VideoPlaybackState(
          phase: VideoPlaybackPhase.paused,
          source: source,
          surface: surface,
          frame: frame,
        ),
      );
    } catch (error) {
      if (_current(token)) _onError(error);
    }
  }

  Future<void> play() async {
    if (state.source == null ||
        state.surface == null ||
        state.frame == null ||
        state.phase == VideoPlaybackPhase.loading ||
        state.phase == VideoPlaybackPhase.seeking) {
      return;
    }
    if (state.phase == VideoPlaybackPhase.ended) await seekTo(Duration.zero);
    if (isClosed ||
        state.phase != VideoPlaybackPhase.paused ||
        state.source == null ||
        state.surface == null ||
        state.frame == null) {
      return;
    }
    final token = ++_generation;
    emit(
      VideoPlaybackState(
        phase: VideoPlaybackPhase.playing,
        source: state.source,
        surface: state.surface,
        frame: state.frame,
      ),
    );
    try {
      await player.play();
    } catch (error) {
      if (_current(token)) _onError(error);
    }
  }

  Future<void> pause() async {
    if (state.surface == null || state.phase != VideoPlaybackPhase.playing) {
      return;
    }
    final token = ++_generation;
    emit(
      VideoPlaybackState(
        phase: VideoPlaybackPhase.pausing,
        source: state.source,
        surface: state.surface,
        frame: state.frame,
      ),
    );
    try {
      final frame = await player.pause();
      if (!_current(token)) return;
      final stoppedFrame = frame ?? state.frame!;
      _validateFrame(state.source!, stoppedFrame);
      _lastSerial = stoppedFrame.serial;
      emit(
        VideoPlaybackState(
          phase: VideoPlaybackPhase.paused,
          source: state.source,
          surface: state.surface,
          frame: stoppedFrame,
        ),
      );
    } catch (error) {
      if (_current(token)) _onError(error);
    }
  }

  bool _current(int token) => !isClosed && token == _generation;
  void _validateFrame(VideoSource source, PresentedVideoFrame frame) {
    if (source.frameAt(frame.presentationTime) != frame.presentationTime ||
        frame.presentationTime >= source.duration) {
      throw StateError('Displayed frame does not belong to the source index.');
    }
  }

  void _onEvent(VideoPlaybackEvent event) {
    if (isClosed || state.phase != VideoPlaybackPhase.playing) return;
    if (event is VideoPlaybackEnded) {
      emit(
        VideoPlaybackState(
          phase: VideoPlaybackPhase.ended,
          source: state.source,
          surface: state.surface,
          frame: state.frame,
        ),
      );
    } else if (event is PresentedVideoFrame && event.serial > _lastSerial) {
      try {
        _validateFrame(state.source!, event);
        _lastSerial = event.serial;
        emit(
          VideoPlaybackState(
            phase: VideoPlaybackPhase.playing,
            source: state.source,
            surface: state.surface,
            frame: event,
          ),
        );
      } catch (error) {
        _onError(error);
      }
    }
  }

  void _onError(Object error) {
    if (!isClosed) {
      final wasPlaying =
          state.phase == VideoPlaybackPhase.playing ||
          state.phase == VideoPlaybackPhase.pausing;
      final token = ++_generation;
      emit(
        VideoPlaybackState(
          phase: VideoPlaybackPhase.failed,
          source: state.source,
          surface: state.surface,
          frame: state.frame,
          error: error,
        ),
      );
      if (wasPlaying) unawaited(_stopAfterFailure(token, error));
    }
  }

  Future<void> _stopAfterFailure(int token, Object cause) async {
    try {
      await player.pause();
    } catch (stopError) {
      if (_current(token)) {
        emit(
          VideoPlaybackState(
            phase: VideoPlaybackPhase.failed,
            source: state.source,
            surface: state.surface,
            frame: state.frame,
            error: VideoPlaybackStopFailure(cause, stopError),
          ),
        );
      }
    }
  }

  @override
  Future<void> close() async {
    ++_generation;
    await _subscription.cancel();
    await super.close();
  }
}

class VideoPlaybackStopFailure {
  const VideoPlaybackStopFailure(this.cause, this.stopError);
  final Object cause, stopError;
}
