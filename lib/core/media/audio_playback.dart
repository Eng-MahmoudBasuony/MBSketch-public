import 'dart:async';

import 'audio_source.dart';

import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';

import '../document/domain/project.dart';
import '../rendering/timeline.dart';
import '../rendering/audio_timeline.dart';

class _SeekRequest {
  _SeekRequest(
    this.plan,
    this.time,
    this.playing,
    this.generation, {
    this.voiceOnly = false,
  });
  final ProjectPlan plan;
  final double time;
  final bool playing, voiceOnly;
  final int generation;
  final done = Completer<void>();
  void cancel() {
    if (!done.isCompleted) done.complete();
  }
}

class AudioPlayback {
  AudioPlayback({AudioPlayer Function()? createPlayer})
    : _createPlayer = createPlayer ?? AudioPlayer.new;

  final AudioPlayer Function() _createPlayer;
  bool _disposed = false;
  Future<void>? _disposal;
  AudioPlayer? _music, _voice;
  StreamSubscription<Duration>? _musicPosition, _voicePosition;
  StreamSubscription<void>? _musicComplete;
  AudioClip? _activeMusic;
  AudioRegion? _musicRegion;
  double? _lastGain;
  void updateDrawingGain(double time) {
    if (_disposed) return;
    final region = _musicRegion;
    if (region == null || !region.clip.drawingOnly || _activeMusic == null) {
      return;
    }
    final gain = (region.gain(time) * 20).round() / 20;
    if (_lastGain == gain) return;
    _lastGain = gain;
    unawaited(
      _music
          ?.setVolume(region.clip.volume.clamp(0, 1) * gain)
          .catchError((Object _) {}),
    );
  }

  double? _voiceEnd;
  AudioRegion? _currentVoice;
  int _voiceGeneration = 0;
  List<AudioRegion> _voiceRegions = const [];
  ProjectPlan? _voicePlan;
  static const _preparedSourceLimit = 3; // Current, next and a nearby seek.
  final Map<AudioClip, Future<Source>> _voiceSources = {};
  Future<Source> _voiceSource(AudioClip clip) {
    final cached = _voiceSources[clip];
    if (cached != null) return cached;
    if (_voiceSources.length >= _preparedSourceLimit) {
      _voiceSources.remove(_voiceSources.keys.first);
    }
    late final Future<Source> source;
    source = prepareAudioSource(clip).catchError((Object error) {
      if (identical(_voiceSources[clip], source)) _voiceSources.remove(clip);
      throw error;
    });
    _voiceSources[clip] = source;
    return source;
  }

  void _prepareFollowing(AudioRegion region) {
    for (final next in _voiceRegions) {
      if (next.start >= region.start + region.duration - 1e-6) {
        unawaited(
          _voiceSource(next.clip).then<void>((_) {}, onError: (Object _) {}),
        );
        return;
      }
    }
  }

  AudioRegion? _voiceAt(ProjectPlan plan, double time) {
    if (!identical(plan, _voicePlan)) {
      _voicePlan = plan;
      _voiceSources.clear();
      _voiceRegions = resolveAudioRegions(plan)
          .where((r) => !r.loop)
          .toList(growable: false);
    }
    for (final r in _voiceRegions) {
      if (r.sourceTime(time) != null) return r;
    }
    return null;
  }

  Future<void> updateNarration(ProjectPlan plan, double time) async {
    if (_disposed) return;
    if (_seeking) return;
    final region = _voiceAt(plan, time);
    if (identical(region, _currentVoice)) return;
    _currentVoice = region;
    final request = _SeekRequest(
      plan,
      time,
      true,
      ++_generation,
      voiceOnly: true,
    );
    _pendingSeek = request;
    unawaited(_drainSeeks());
    await request.done.future;
  }

  int _generation = 0;
  _SeekRequest? _pendingSeek, _activeSeek;
  bool _seeking = false;
  Future<void> _pauseTail = Future<void>.value();
  AudioPlayer get musicPlayer {
    if (_music == null) {
      _music = _createPlayer();
      _musicComplete = _music!.onPlayerComplete.listen((_) async {
        final clip = _activeMusic;
        final generation = _generation;
        if (clip == null) return;
        await _music!.seek(
          Duration(microseconds: (clip.trimStart * 1e6).round()),
        );
        if (generation == _generation && _activeMusic != null) {
          await _music!.resume();
        }
      });
      _musicPosition = _music!.onPositionChanged.listen((position) {
        final clip = _activeMusic;
        if (clip != null &&
            clip.trimEnd > clip.trimStart &&
            position.inMilliseconds >= clip.trimEnd * 1000) {
          _music!.seek(Duration(microseconds: (clip.trimStart * 1e6).round()));
        }
      });
    }
    return _music!;
  }

  AudioPlayer get voicePlayer {
    if (_voice == null) {
      _voice = _createPlayer();
      _voicePosition = _voice!.onPositionChanged.listen((position) {
        if (_voiceEnd != null && position.inMilliseconds >= _voiceEnd! * 1000) {
          _voice!.pause();
        }
      });
    }
    return _voice!;
  }

  Future<void> pause() {
    if (_disposed) return Future<void>.value();
    ++_generation;
    ++_voiceGeneration;
    _currentVoice = null;
    _activeMusic = null;
    _voiceEnd = null;
    // Issue both pauses now. A subsequent seek awaits their completion so a
    // delayed pause cannot silence the newer session after it has resumed.
    _pendingSeek?.cancel();
    _pendingSeek = null;
    _activeSeek?.cancel();
    _musicRegion = null;
    _pauseTail = Future.wait<void>([
      _pauseTail.catchError((Object _) {}),
      if (_music != null) _music!.pause(),
      if (_voice != null) _voice!.pause(),
    ]).then((_) {});
    return _pauseTail;
  }

  Future<void> seek(ProjectPlan plan, double time, bool playing) {
    if (_disposed) return Future<void>.value();
    final request = _SeekRequest(plan, time, playing, ++_generation);
    _activeMusic = null;
    _voiceEnd = null;
    // One active media operation and one replaceable request; pointer scrubbing
    // cannot accumulate an unbounded chain while a source is loading.
    _pendingSeek?.cancel();
    _activeSeek?.cancel();
    _pendingSeek = request;
    unawaited(_drainSeeks());
    return request.done.future;
  }

  Future<void> _drainSeeks() async {
    if (_seeking) return;
    _seeking = true;
    try {
      while (_pendingSeek != null) {
        final request = _pendingSeek!;
        _pendingSeek = null;
        _activeSeek = request;
        try {
          await _pauseTail;
          if (request.generation == _generation) {
            if (request.voiceOnly) {
              await _seekVoice(
                _voiceAt(request.plan, request.time),
                request.time,
                request.generation,
                ++_voiceGeneration,
              );
            } else {
              await _seek(
                request.plan,
                request.time,
                request.playing,
                request.generation,
              );
            }
          }
          request.cancel();
        } catch (error, stack) {
          if (!request.done.isCompleted) {
            request.done.completeError(error, stack);
          }
        } finally {
          _activeSeek = null;
        }
      }
    } finally {
      _seeking = false;
    }
  }

  Future<void> _seek(
    ProjectPlan plan,
    double time,
    bool playing,
    int generation,
  ) async {
    _activeMusic = null;
    _voiceEnd = null;
    await _music?.stop();
    if (generation != _generation) return;
    await _voice?.stop();
    if (!playing || generation != _generation) return;
    final music = plan.project.music;
    if (music != null) {
      final player = musicPlayer;
      final source = await prepareAudioSource(music);
      if (generation != _generation) return;
      await player.setSource(source);
      if (generation != _generation) return;
      await player.setVolume(music.volume.clamp(0, 1));
      if (generation != _generation) return;
      await player.setReleaseMode(ReleaseMode.stop);
      if (generation != _generation) return;
      final natural = await player.getDuration();
      if (generation != _generation) return;
      final region = resolveAudioRegions(plan).first;
      _musicRegion = region;
      _lastGain = null;
      await player.setVolume(music.volume.clamp(0, 1) * region.gain(time));
      final offset = region.sourceTime(
        time,
        naturalDuration: natural == null ? null : natural.inMicroseconds / 1e6,
      );
      if (generation != _generation) return;
      if (offset != null) {
        _activeMusic = music;
        await player.seek(Duration(microseconds: (offset * 1e6).round()));
        if (generation == _generation) await player.resume();
      }
    }
    if (generation != _generation) return;
    final region = _voiceAt(plan, time);
    _currentVoice = region;
    await _seekVoice(region, time, generation, ++_voiceGeneration);
  }

  Future<void> _seekVoice(
    AudioRegion? region,
    double time,
    int generation,
    int voiceGeneration,
  ) async {
    bool current() =>
        generation == _generation && voiceGeneration == _voiceGeneration;
    _voiceEnd = null;
    await _voice?.stop();
    if (!current() || region == null) return;
    final voice = region.clip;
    // Reject times outside this scene before loading media. Invalid trimEnd
    // values consistently mean no explicit end, as in export filtering.
    if (region.sourceTime(time) == null) return;
    final player = voicePlayer;
    final source = await _voiceSource(voice);
    if (!current()) return;
    await player.setSource(source);
    if (!current()) return;
    await player.setVolume(voice.volume.clamp(0, 1));
    if (!current()) return;
    await player.setReleaseMode(ReleaseMode.stop);
    if (!current()) return;
    final natural = await player.getDuration();
    if (!current()) return;
    final naturalSeconds = natural == null
        ? null
        : natural.inMicroseconds / 1e6;
    final offset = region.sourceTime(time, naturalDuration: naturalSeconds);
    if (offset == null) return;
    _voiceEnd = region.trimStart + region.duration;
    if (region.trimEnd != null) {
      _voiceEnd = math.min(_voiceEnd!, region.trimEnd!);
    }
    if (naturalSeconds != null) {
      _voiceEnd = math.min(_voiceEnd!, naturalSeconds);
    }
    await player.seek(Duration(microseconds: (offset * 1e6).round()));
    if (current()) {
      await player.resume();
      if (current()) _prepareFollowing(region);
    }
  }

  Future<void> dispose() => _disposal ??= _dispose();

  Future<void> _dispose() async {
    _disposed = true;
    _voiceSources.clear();
    _voicePlan = null;
    _voiceRegions = const [];
    ++_generation;
    ++_voiceGeneration;
    _currentVoice = null;
    _pendingSeek?.cancel();
    _pendingSeek = null;
    _activeSeek?.cancel();
    _activeMusic = null;
    _musicRegion = null;
    _voiceEnd = null;
    await _pauseTail.catchError((Object _) {});
    await _musicComplete?.cancel();
    await _musicPosition?.cancel();
    await _voicePosition?.cancel();
    await _music?.dispose();
    await _voice?.dispose();
    _music = null;
    _voice = null;
  }
}
