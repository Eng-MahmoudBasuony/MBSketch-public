import 'dart:async';

import 'package:flutter/services.dart';

import '../domain/contracts/video_playback.dart';
import '../../../core/document/domain/project_json_values.dart' show newId;
import '../domain/video_source.dart';

class NativeVideoPlayback implements VideoPlayback {
  NativeVideoPlayback({MethodChannel? methods, EventChannel? events})
    : _methods = methods ?? const MethodChannel('mbsketch/video-playback'),
      _events = events ?? const EventChannel('mbsketch/video-playback-frames');
  final String _owner = newId();
  final MethodChannel _methods;
  final EventChannel _events;
  final _frames = StreamController<VideoPlaybackEvent>.broadcast(sync: true);
  StreamSubscription<dynamic>? _subscription;
  int? _session;
  bool _closed = false;
  Future<void>? _closing;
  int _generation = 0;
  @override
  Stream<VideoPlaybackEvent> get events => _frames.stream;

  @override
  Future<VideoPlaybackSurface> prepare(
    VideoSource source, {
    String? preparedAudioPath,
  }) async {
    if (_closed) throw StateError('Video player closed.');
    if (preparedAudioPath != null && preparedAudioPath.isEmpty) {
      throw ArgumentError('Invalid prepared audio path.');
    }
    final token = ++_generation;
    final response = await _methods.invokeMethod<Object?>('prepare', {
      'owner': _owner,
      'path': source.path,
      'preparedAudioPath': ?preparedAudioPath,
      'originUs': source.firstPresentationTime.inMicroseconds,
    });
    if (response is! Map ||
        response['session'] is! int ||
        response['textureId'] is! int) {
      throw const FormatException('Invalid native video surface.');
    }
    final session = response['session'] as int;
    if (_closed || token != _generation) {
      await _disposeOwned(session: session);
      throw StateError('Superseded video prepare.');
    }
    final surface = VideoPlaybackSurface(response['textureId'] as int);
    _session = session;
    // One owned subscription per player lifetime. Session tags discard events
    // queued by a replaced native source; no source re-analysis on playback.
    _subscription ??= _events.receiveBroadcastStream().listen(
      (packet) {
        if (_closed || packet is! Map || packet['session'] != _session) return;
        try {
          if (packet['kind'] == 'ended') {
            _frames.add(const VideoPlaybackEnded());
          } else {
            _frames.add(decodePresentedVideoFrame(packet));
          }
        } catch (error, stack) {
          _frames.addError(error, stack);
        }
      },
      onError: (Object error, StackTrace stack) {
        if (!_closed) _frames.addError(error, stack);
      },
    );
    return surface;
  }

  Map<String, Object> get _arguments {
    final session = _session;
    if (_closed || session == null) {
      throw StateError('Video player is not prepared.');
    }
    return {'owner': _owner, 'session': session};
  }

  @override
  Future<PresentedVideoFrame> seek(SourceFrameTime sourceTime) async {
    final args = _arguments;
    final response = await _methods.invokeMethod<Object?>('seek', {
      ...args,
      'value': sourceTime.value,
      'timescale': sourceTime.timescale,
    });
    if (_closed || response is! Map || response['session'] != _session) {
      throw StateError('Superseded video seek.');
    }
    return decodePresentedVideoFrame(response);
  }

  @override
  Future<void> play() => _methods.invokeMethod<void>('play', _arguments);
  @override
  Future<PresentedVideoFrame?> pause() async {
    final token = _generation;
    final response = await _methods.invokeMethod<Object?>('pause', _arguments);
    if (_closed ||
        token != _generation ||
        response is! Map ||
        response['session'] != _session) {
      throw StateError('Superseded video pause.');
    }
    return decodePresentedVideoFrame(response);
  }

  @override
  Future<void> setVolume(double volume) {
    if (!volume.isFinite || volume < 0 || volume > 1) {
      throw ArgumentError('Invalid volume.');
    }
    return _methods.invokeMethod<void>('volume', {
      ..._arguments,
      'volume': volume,
    });
  }

  @override
  Future<void> close() => _closing ??= _close();

  Future<void> _close() async {
    if (_closed) return;
    _closed = true;
    ++_generation;
    await _subscription?.cancel();
    _subscription = null;
    _session = null;
    try {
      await _disposeOwned();
    } finally {
      await _frames.close();
    }
  }

  Future<void> _disposeOwned({int? session}) async {
    try {
      await _methods.invokeMethod<void>('dispose', {
        'owner': _owner,
        'session': ?session,
      });
    } on PlatformException catch (error) {
      if (error.code != 'stale-session') rethrow;
    }
  }
}

PresentedVideoFrame decodePresentedVideoFrame(Object? value) {
  if (value is! Map ||
      value['kind'] != 'frame' ||
      [
        'serial',
        'presentationUs',
        'clockUs',
        'width',
        'height',
      ].any((key) => value[key] is! int)) {
    throw const FormatException('Invalid displayed frame packet.');
  }
  return PresentedVideoFrame(
    serial: value['serial'] as int,
    presentationTime: Duration(microseconds: value['presentationUs'] as int),
    clockTime: Duration(microseconds: value['clockUs'] as int),
    width: value['width'] as int,
    height: value['height'] as int,
  );
}
