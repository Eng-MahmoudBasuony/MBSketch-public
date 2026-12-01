import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../application/startup_intro_cubit.dart';
import '../application/startup_motion.dart';
import '../../../core/document/domain/project.dart';
import '../../../core/media/audio_source.dart';

/// Separate opening players; project audio and shared staged sources are borrowed
/// neither disposed nor deleted here. The editor composition owns this service.
class StartupIntroAudio
    implements StartupIntroAudioPort, StartupPencilMotionPort {
  StartupIntroAudio({
    AudioPlayer Function()? createPlayer,
    Future<Source> Function(String asset)? loadSource,
    Future<void> Function(Duration duration)? delay,
  }) : _createPlayer = createPlayer ?? _openingPlayer,
       _loadSource = loadSource ?? _assetSource,
       _delay = delay ?? Future<void>.delayed,
       motionDriven =
           createPlayer == null &&
           !kIsWeb &&
           defaultTargetPlatform == TargetPlatform.macOS;

  @override
  final bool motionDriven;
  static const _motionChannel = MethodChannel('mbsketch/startup-pencil');
  static const motionUpdateInterval = Duration(milliseconds: 60);
  bool _nativePrepared = false, _pulsePending = false;
  DateTime? _lastMotion, _lastPulse;
  double _motionSpeed = 0;

  @override
  void updatePencilMotion(double speed) {
    if (!motionDriven || _disposed || !_enabled || !speed.isFinite) return;
    _motionSpeed = speed.clamp(0.0, 1.0);
    _lastMotion = DateTime.now();
    _pulse();
  }

  void _pulse() {
    final now = DateTime.now();
    if (!_nativePrepared ||
        _pulsePending ||
        _disposed ||
        !_enabled ||
        (_lastPulse != null &&
            _motionSpeed > 0 &&
            now.difference(_lastPulse!) < motionUpdateInterval)) {
      return;
    }
    _lastPulse = now;
    _pulsePending = true;
    final fresh =
        _lastMotion != null &&
        now.difference(_lastMotion!) <= StartupMotion.soundFreshness;
    _motionChannel
        .invokeMethod<void>('motion', {
          'volume': fresh ? pencilVolume * _motionSpeed : 0.0,
        })
        .catchError((Object error) {
          debugPrint('Opening motion audio unavailable: $error');
        })
        .whenComplete(() => _pulsePending = false);
  }

  static const pencilAsset = 'assets/sounds/writing_pencil.wav';
  static const basmalaAsset = 'assets/sounds/startup-basmala.mp3';
  static const pencilVolume = .18;
  static const basmalaVolume = .65;
  static const fadeSteps = 4;
  static const fadeStepDuration = Duration(milliseconds: 20);

  final AudioPlayer Function() _createPlayer;
  final Future<Source> Function(String) _loadSource;
  final Future<void> Function(Duration) _delay;
  AudioPlayer? _pencil, _basmala;
  Future<void> _tail = Future.value();
  Future<void>? _pencilSilence;
  bool _enabled = true, _disposed = false, _basmalaRequested = false;
  int _pencilEpoch = 0, _soundEpoch = 0;

  // Opening audio has no position consumers. The plugin otherwise creates a
  // per-frame position poller even when nobody subscribes to its position stream.
  // This supported setter disposes that default updater; project players remain
  // unchanged, and an injected player's explicit policy remains its owner's.
  static AudioPlayer _openingPlayer() => AudioPlayer()..positionUpdater = null;

  static Future<Source> _assetSource(String asset) async {
    final data = await rootBundle.load(asset);
    return prepareAudioSource(
      AudioClip(
        name: asset.split('/').last,
        data: base64Encode(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        ),
      ),
    );
  }

  Future<void> _serial(Future<void> Function() operation) {
    return _tail = _tail.then((_) async {
      try {
        await operation();
      } catch (error) {
        debugPrint('Opening audio unavailable: $error');
      }
    });
  }

  bool _canStartPencil(int epoch) =>
      !_disposed && _enabled && epoch == _pencilEpoch;

  @override
  Future<void> startPencil() {
    final epoch = _pencilEpoch;
    return _serial(() async {
      if (!_canStartPencil(epoch) || _pencil != null || _nativePrepared) return;
      final source = await _loadSource(pencilAsset);
      if (!_canStartPencil(epoch)) return;
      if (motionDriven && source is DeviceFileSource) {
        await _motionChannel.invokeMethod<void>('prepare', {
          'path': source.path,
        });
        if (!_canStartPencil(epoch)) {
          await _motionChannel.invokeMethod<void>('stop');
          return;
        }
        _nativePrepared = true;
        _pulse();
        return;
      }
      final player = _pencil = _createPlayer();
      await player.setReleaseMode(ReleaseMode.loop);
      await player.setSource(source);
      await player.setVolume(0);
      if (!_canStartPencil(epoch)) return;
      await player.resume();
      for (var step = 1; step <= fadeSteps; step++) {
        await _delay(fadeStepDuration);
        if (!_canStartPencil(epoch)) return;
        await player.setVolume(pencilVolume * step / fadeSteps);
      }
    });
  }

  Future<bool> _stopPencil({required bool fade, int? epoch}) async {
    final player = _pencil;
    if (player == null) return true;
    final stopEpoch = epoch ?? _pencilEpoch;
    var stopped = false;
    try {
      if (fade && !_disposed && _enabled) {
        for (var step = fadeSteps - 1; step >= 0; step--) {
          if (_disposed || !_enabled || stopEpoch != _pencilEpoch) break;
          await player.setVolume(pencilVolume * step / fadeSteps);
          await _delay(fadeStepDuration);
        }
      }
      await player.stop();
      stopped = true;
    } catch (error) {
      debugPrint('Opening pencil stop unavailable: $error');
    }
    // Retire the published player before native disposal starts. Immediate
    // endpoint requests can still silence the active player, but never address
    // this retired instance while its asynchronous dispose is in flight.
    final silence = _pencilSilence;
    _pencil = null;
    await silence;
    try {
      await player.dispose();
      stopped = true;
    } catch (error) {
      // A failed disposal remains owned for serial cleanup/retry, even when
      // stop succeeded. Do not lose the resource merely to suppress warnings.
      _pencil = player;
      debugPrint('Opening pencil disposal unavailable: $error');
    }
    // If neither stop nor disposal succeeded, never overlap another sound.
    return stopped;
  }

  @override
  Future<void> fadeStopPencil({bool immediately = false}) {
    final epoch = ++_pencilEpoch;
    if (motionDriven) {
      _nativePrepared = false;
      _lastMotion = null;
      _motionSpeed = 0;
      return _serial(
        () => _motionChannel.invokeMethod<void>(
          immediately ? 'stop' : 'fadeStop',
        ),
      );
    }
    // The endpoint must issue silence now, even while an earlier source/fade
    // is pending. Actual stop/disposal still uses the player's serial owner.
    final silence = immediately ? _silencePencil() : Future<void>.value();
    return _serial(() async {
      await silence;
      await _stopPencil(fade: !immediately, epoch: epoch);
    });
  }

  Future<void> _silencePencil() {
    final player = _pencil;
    if (player == null) return Future<void>.value();
    // Coalesce concurrent zero-volume requests for this active player. The
    // serial owner drains this bounded future before retiring native resources.
    return _pencilSilence ??= _setPencilSilence(player).whenComplete(() {
      _pencilSilence = null;
    });
  }

  Future<void> _setPencilSilence(AudioPlayer player) async {
    try {
      await player.setVolume(0);
    } catch (error) {
      debugPrint('Opening pencil silence unavailable: $error');
    }
  }

  @override
  Future<void> playBasmalaOnce() {
    if (_basmalaRequested) return _tail;
    _basmalaRequested = true;
    final epoch = _soundEpoch;
    return _serial(() async {
      if (_disposed || !_enabled || epoch != _soundEpoch) return;
      if (!await _stopPencil(fade: true)) return;
      final source = await _loadSource(basmalaAsset);
      if (_disposed || !_enabled || epoch != _soundEpoch) return;
      final player = _basmala = _createPlayer();
      await player.setReleaseMode(ReleaseMode.release);
      await player.setSource(source);
      await player.setVolume(basmalaVolume);
      if (!_disposed && _enabled && epoch == _soundEpoch) await player.resume();
    });
  }

  @override
  Future<void> setEnabled(bool enabled) {
    _enabled = enabled;
    if (!enabled) {
      _pencilEpoch++;
      _soundEpoch++;
    }
    return _serial(() async {
      if (enabled || _disposed) return;
      if (motionDriven) {
        _nativePrepared = false;
        await _motionChannel.invokeMethod<void>('stop');
      }
      await _stopPencil(fade: false);
      await _basmala?.stop();
    });
  }

  Future<void> dispose() {
    if (_disposed) return _tail;
    _disposed = true;
    _pencilEpoch++;
    _soundEpoch++;
    return _serial(() async {
      if (motionDriven) {
        _nativePrepared = false;
        await _motionChannel.invokeMethod<void>('stop');
      }
      await _stopPencil(fade: false);
      final player = _basmala;
      _basmala = null;
      await player?.dispose();
    });
  }
}
