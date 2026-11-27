import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart' hide Transition;

import '../domain/project.dart';
import '../engine/timeline.dart';
import '../infrastructure/audio_playback.dart';

class AudioTrimState {
  const AudioTrimState({
    required this.start,
    required this.end,
    required this.position,
    this.playing = false,
    this.busy = false,
    this.error,
  });
  final double start, end, position;
  final bool playing, busy;
  final String? error;
  bool valid(double duration) =>
      start.isFinite &&
      end.isFinite &&
      start >= 0 &&
      end <= duration &&
      end > start;
}

/// Temporary trim and audition state. Borrows the player owned by the view;
/// never changes the document or the encoded original source.
class AudioTrimCubit extends Cubit<AudioTrimState> {
  AudioTrimCubit(this.source, this.playback)
    : super(
        AudioTrimState(
          start: source.clip.trimStart,
          end: source.clip.trimEnd > 0
              ? source.clip.trimEnd.clamp(0, source.sourceDuration)
              : source.sourceDuration,
          position: source.clip.trimStart,
        ),
      );
  final SceneAudioClip source;
  final AudioPlayback playback;
  StreamSubscription<Duration>? _positions;
  StreamSubscription<void>? _completion;
  int _generation = 0;
  double? _previewEnd;
  double get duration => source.sourceDuration;
  bool get valid => state.valid(duration);
  AudioClip get trimmed => AudioClip(
    name: source.clip.name,
    data: source.clip.data,
    beforeLeveling: source.clip.beforeLeveling,
    trimStart: state.start,
    trimEnd: state.end == duration ? 0 : state.end,
    volume: source.clip.volume,
    drawingOnly: source.clip.drawingOnly,
  );

  late final ProjectPlan _plan = _sourcePlan();
  ProjectPlan _sourcePlan() {
    final audio = AudioClip(
      name: source.clip.name,
      data: source.clip.data,
      beforeLeveling: source.clip.beforeLeveling,
      volume: source.clip.volume,
    );
    final scene = Scene(
      audioClips: [
        SceneAudioClip(
          id: source.id,
          clip: audio,
          start: 0,
          sourceDuration: duration,
        ),
      ],
    );
    return ProjectPlan(DoodleProject(scenes: [scene]), [
      SceneSegment(ScenePlan(scene, [], duration), 0, 0, Transition.none),
    ], duration);
  }

  void bounds(double start, double end) {
    if (state.busy) return;
    unawaited(pause());
    emit(
      AudioTrimState(
        start: start,
        end: end,
        position: state.position.clamp(0.0, duration),
      ),
    );
  }

  void _listen() {
    _positions ??= playback.voicePlayer.onPositionChanged.listen((value) {
      if (isClosed || state.busy || !state.playing) return;
      final position = value.inMicroseconds / Duration.microsecondsPerSecond;
      if (_previewEnd != null && position >= _previewEnd!) {
        final end = _previewEnd!;
        unawaited(pause());
        emit(
          AudioTrimState(
            start: state.start,
            end: state.end,
            position: end.clamp(0.0, duration),
          ),
        );
      } else {
        emit(
          AudioTrimState(
            start: state.start,
            end: state.end,
            position: position.clamp(0.0, duration),
            playing: true,
          ),
        );
      }
    });
    _completion ??= playback.voicePlayer.onPlayerComplete.listen((_) {
      if (!isClosed) unawaited(pause());
    });
  }

  Future<void> pause() async {
    _generation++;
    _previewEnd = null;
    if (!isClosed) {
      emit(
        AudioTrimState(
          start: state.start,
          end: state.end,
          position: state.position,
        ),
      );
    }
    await playback.pause();
  }

  bool _resumeScrub = false;
  void beginScrub() {
    _resumeScrub = state.playing;
    unawaited(pause());
  }

  void scrub(double position) {
    if (isClosed) return;
    emit(
      AudioTrimState(
        start: state.start,
        end: state.end,
        position: position.clamp(0.0, duration),
      ),
    );
  }

  Future<void> endScrub(double position) =>
      _seek(position, _resumeScrub, previewEnd: duration);

  Future<void> seek(double position) =>
      _seek(position, state.playing, previewEnd: _previewEnd);

  Future<void> play({bool original = false}) {
    if (!valid && !original) {
      return Future.value();
    }
    final start = original ? 0.0 : state.start;
    final end = original ? duration : state.end;
    final position = state.position >= start && state.position < end
        ? state.position
        : start;
    return _seek(position, true, previewEnd: end);
  }

  Future<void> _seek(
    double position,
    bool playing, {
    double? previewEnd,
  }) async {
    if (isClosed || duration <= 0) return;
    final generation = ++_generation;
    final target = position.clamp(0.0, duration);
    _previewEnd = previewEnd;
    emit(
      AudioTrimState(
        start: state.start,
        end: state.end,
        position: target,
        busy: true,
      ),
    );
    try {
      _listen();
      await playback.seek(_plan, target, playing && target < duration);
      if (!isClosed && generation == _generation) {
        emit(
          AudioTrimState(
            start: state.start,
            end: state.end,
            position: target,
            playing: playing && target < duration,
          ),
        );
      }
    } catch (_) {
      if (!isClosed && generation == _generation) {
        emit(
          AudioTrimState(
            start: state.start,
            end: state.end,
            position: target,
            error: 'Unable to preview audio.',
          ),
        );
      }
    }
  }

  @override
  Future<void> close() async {
    _generation++;
    await _positions?.cancel();
    await _completion?.cancel();
    await playback.pause();
    await super.close();
  }
}
