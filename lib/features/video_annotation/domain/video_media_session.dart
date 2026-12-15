import 'package:flutter_bloc/flutter_bloc.dart';

import 'audio/video_audio_mixer.dart';
import 'audio/video_audio_plan.dart';
import 'contracts/video_playback.dart';
import 'sessions/video_playback_cubit.dart';
import 'video_annotation_document.dart';

enum VideoMediaPhase { idle, preparing, ready, failed }

class VideoMediaState {
  const VideoMediaState({this.phase = VideoMediaPhase.idle, this.error});
  final VideoMediaPhase phase;
  final Object? error;
}

/// Route composition owner: ownership of [player] transfers to this session.
/// Viewports borrow [playback]. The mixer is borrowed; prepared files are owned
/// here and released only after the native item has relinquished them.
class VideoMediaSession extends Cubit<VideoMediaState> {
  VideoMediaSession({required this.player, required this.mixer})
    : playback = VideoPlaybackCubit(player),
      super(const VideoMediaState());
  final VideoPlayback player;
  final VideoAudioMixer mixer;
  final VideoPlaybackCubit playback;
  final _jobs = <Future<void>>{};
  final _ownedAudio = <PreparedVideoAudio>{};
  VideoAudioMixPreparation? _operation;
  VideoAnnotationDocument? _requested, _installed;
  List<(double, double)>? _requestedDrawingWindows;
  List<(double, double)>? _installedDrawingWindows;
  Future<void> _handoffs = Future.value();
  Future<void>? _closing;
  int _generation = 0;

  Future<void> update(
    VideoAnnotationDocument document, {
    List<(double, double)>? drawingWindows,
    Future<List<(double, double)>> Function()? prepareDrawingWindows,
  }) {
    if (_closing != null || isClosed) return Future.value();
    final activity = document.audio.any((a) => a.clip.drawingOnly)
        ? drawingWindows
        : null;
    if (_requested != null &&
        _sameInputs(_requested!, document) &&
        (prepareDrawingWindows == null
            ? _sameWindows(_requestedDrawingWindows, activity)
            : state.phase == VideoMediaPhase.ready &&
                  _sameDrawingInputs(_requested!, document)) &&
        state.phase != VideoMediaPhase.failed) {
      return Future.value();
    }
    _requested = document;
    _requestedDrawingWindows = activity == null
        ? null
        : List.unmodifiable(activity);
    final token = ++_generation;
    _operation?.cancel();
    _operation = null;
    emit(const VideoMediaState(phase: VideoMediaPhase.preparing));
    final job = _prepare(
      document,
      token,
      _requestedDrawingWindows,
      document.audio.any((a) => a.clip.drawingOnly)
          ? prepareDrawingWindows
          : null,
    );
    _jobs.add(job);
    return job.whenComplete(() => _jobs.remove(job));
  }

  bool _current(int token) =>
      _closing == null && !isClosed && token == _generation;

  Future<void> _prepare(
    VideoAnnotationDocument document,
    int token,
    List<(double, double)>? drawingWindows,
    Future<List<(double, double)>> Function()? prepareDrawingWindows,
  ) async {
    PreparedVideoAudio? candidate;
    try {
      await playback.pause();
      if (!_current(token)) return;
      if (prepareDrawingWindows != null) {
        drawingWindows = List.unmodifiable(await prepareDrawingWindows());
        if (!_current(token)) return;
        _requestedDrawingWindows = drawingWindows;
      }
      // A superseded handoff may still have replaced the native item. Await its
      // ownership bookkeeping before deciding that the installed mix is reusable.
      await _handoffs;
      if (!_current(token)) return;
      // Geometry or tracking edits may leave audible activity unchanged.
      if (_installed != null &&
          playback.state.phase == VideoPlaybackPhase.paused &&
          _sameInputs(_installed!, document) &&
          _sameWindows(_installedDrawingWindows, drawingWindows)) {
        _installed = document;
        emit(const VideoMediaState(phase: VideoMediaPhase.ready));
        return;
      }
      final plan = VideoAudioPlan.prepare(
        document,
        drawingWindows: drawingWindows,
      );
      // The original track already belongs to the one native video clock. Do
      // not decode a long movie to PCM merely to open it or change its gain.
      // Prepared composition is needed only when additional audio is present.
      if (document.audio.isNotEmpty && plan.inputs.isNotEmpty) {
        final operation = mixer.prepare(plan);
        _operation = operation;
        candidate = await operation.result;
        if (identical(_operation, operation)) _operation = null;
      }
      if (!_current(token)) return;
      // Serialize native item replacements; asynchronous PCM preparation can be
      // superseded, but its file must not disappear during an accepted load.
      final previousHandoff = _handoffs;
      final handoff = () async {
        await previousHandoff;
        if (!_current(token)) return;
        final previous = _installed;
        final position =
            previous != null && identical(previous.source, document.source)
            ? playback.state.position
            : Duration.zero;
        if (candidate != null) _ownedAudio.add(candidate);
        await playback.load(
          document.source,
          originalVolume: document.originalAudioVolume,
          preparedAudioPath: candidate?.path,
        );
        // Accepted prepare relinquishes the previous native item before
        // completing, including decoder failures. Retain the newly owned file.
        final released = _ownedAudio
            .where((audio) => !identical(audio, candidate))
            .toList();
        for (final audio in released) {
          await audio.close();
          _ownedAudio.remove(audio);
        }
        if (playback.state.phase != VideoPlaybackPhase.paused) {
          _installed = null;
          _installedDrawingWindows = null;
          if (!_current(token)) return;
          throw StateError(
            'Video media preparation failed: ${playback.state.error}',
          );
        }
        _installed = document;
        _installedDrawingWindows = drawingWindows;
        if (!_current(token)) return;
        if (position > Duration.zero && position < document.source.duration) {
          await playback.seekTo(position);
          if (!_current(token)) return;
          if (playback.state.phase != VideoPlaybackPhase.paused) {
            throw StateError('Video media position could not be restored.');
          }
        }
        emit(const VideoMediaState(phase: VideoMediaPhase.ready));
      }();
      // A handled failure never poisons the next replacement queue.
      _handoffs = handoff.then<void>(
        (_) {},
        onError: (Object _, StackTrace _) {},
      );
      await handoff;
    } catch (error) {
      if (_current(token)) {
        _operation = null;
        emit(VideoMediaState(phase: VideoMediaPhase.failed, error: error));
      }
    } finally {
      if (candidate != null && !_ownedAudio.contains(candidate)) {
        await candidate.close();
      }
    }
  }

  static bool _sameInputs(
    VideoAnnotationDocument a,
    VideoAnnotationDocument b,
  ) {
    if (!identical(a.source, b.source) ||
        a.originalAudioVolume != b.originalAudioVolume ||
        a.drawingSettings.audioChannels != b.drawingSettings.audioChannels ||
        a.audio.length != b.audio.length) {
      return false;
    }
    if (identical(a.audio, b.audio)) return true;
    for (var i = 0; i < a.audio.length; i++) {
      final x = a.audio[i], y = b.audio[i];
      if (x.start != y.start ||
          x.duration != y.duration ||
          x.clip.data != y.clip.data ||
          x.clip.trimStart != y.clip.trimStart ||
          x.clip.trimEnd != y.clip.trimEnd ||
          x.clip.volume != y.clip.volume ||
          x.clip.drawingOnly != y.clip.drawingOnly) {
        return false;
      }
    }
    return true;
  }

  static bool _sameWindows(
    List<(double, double)>? a,
    List<(double, double)>? b,
  ) {
    if (identical(a, b)) return true;
    if (a == null || b == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static bool _sameDrawingInputs(
    VideoAnnotationDocument a,
    VideoAnnotationDocument b,
  ) =>
      identical(a.source, b.source) &&
      identical(a.annotations, b.annotations) &&
      identical(a.targets, b.targets) &&
      identical(a.drawingSettings, b.drawingSettings);

  @override
  Future<void> close() =>
      _closing ??= _dispose().whenComplete(() => super.close());

  Future<void> _dispose() async {
    ++_generation;
    _operation?.cancel();
    _operation = null;
    await playback.close();
    await player.close();
    await Future.wait(_jobs.toList());
    await Future.wait(_ownedAudio.map((audio) => audio.close()));
    _ownedAudio.clear();
  }
}
