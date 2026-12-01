import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'startup_cubit.dart';

/// Borrowed optional audio; the editor composition owns and disposes its service.
abstract interface class StartupIntroAudioPort {
  Future<void> startPencil();
  Future<void> fadeStopPencil({bool immediately = false});
  Future<void> playBasmalaOnce();
  Future<void> setEnabled(bool enabled);
}

/// Optional capability: audio follows submitted motion rather than a wall clock.
abstract interface class StartupPencilMotionPort {
  bool get motionDriven;
  void updatePencilMotion(double speed);
}

class StartupIntroState {
  const StartupIntroState({
    required this.startup,
    required this.soundEnabled,
    this.progress = 0,
    this.presented = false,
    this.motionDone = false,
    this.reduceMotion = false,
    this.transitioned = false,
    this.readyPresented = false,
  });

  final StartupState startup;
  final bool soundEnabled;
  final double progress;
  final bool presented, motionDone, reduceMotion, transitioned, readyPresented;
  bool get ready => startup.ready;
  String? get error => startup.error;

  StartupIntroState copyWith({
    StartupState? startup,
    bool? soundEnabled,
    double? progress,
    bool? presented,
    bool? motionDone,
    bool? reduceMotion,
    bool? transitioned,
    bool? readyPresented,
  }) => StartupIntroState(
    startup: startup ?? this.startup,
    soundEnabled: soundEnabled ?? this.soundEnabled,
    progress: progress ?? this.progress,
    presented: presented ?? this.presented,
    motionDone: motionDone ?? this.motionDone,
    reduceMotion: reduceMotion ?? this.reduceMotion,
    transitioned: transitioned ?? this.transitioned,
    readyPresented: readyPresented ?? this.readyPresented,
  );
}

/// Owns the one-shot opening sequence, not preparation, animation timers,
/// players, project audio or editor resources. The view supplies its sole
/// AnimationController's progress and completion; preparation remains borrowed.
class StartupIntroCubit extends Cubit<StartupIntroState> {
  StartupIntroCubit({
    required StartupCubit startup,
    required this.audio,
    bool soundEnabled = true,
    this.saveSoundEnabled,
  }) : super(
         StartupIntroState(startup: startup.state, soundEnabled: soundEnabled),
       ) {
    _subscription = startup.stream.listen(_preparationChanged);
    _enqueue(() async {
      if (!_closing) await _changeAudioEnabled(soundEnabled);
    });
  }

  final StartupIntroAudioPort audio;
  final Future<void> Function(bool)? saveSoundEnabled;
  late final StreamSubscription<StartupState> _subscription;
  Future<void> _audioTail = Future.value();
  Future<void> _saveTail = Future.value();
  // With the presentation's easeInOutSine curve this leaves about126ms
  // of the1400ms cycle, enough for the bounded80ms audio fade.
  static const pencilFadeStartProgress = .98;
  bool _pencilFadeRequested = false;
  bool _closing = false;
  int _soundEpoch = 0;

  void beginPresentation({required bool reduceMotion}) {
    if (_closing || state.presented) return;
    final failed = state.startup.status == StartupStatus.failed;
    emit(
      state.copyWith(
        presented: true,
        reduceMotion: reduceMotion,
        motionDone: reduceMotion || failed,
        progress: reduceMotion || failed ? 1 : 0,
      ),
    );
    if (!state.motionDone) _enqueuePencil();
    _transitionIfReady();
  }

  void updateMotion(double speed) {
    if (_closing ||
        !state.presented ||
        state.motionDone ||
        !state.soundEnabled ||
        state.reduceMotion) {
      return;
    }
    if (audio case final StartupPencilMotionPort motion) {
      motion.updatePencilMotion(speed);
    }
  }

  void updateProgress(double progress) {
    if (_closing ||
        !state.presented ||
        state.motionDone ||
        !progress.isFinite) {
      return;
    }
    final value = progress.clamp(state.progress, 1.0).toDouble();
    if (value == state.progress) return;
    emit(state.copyWith(progress: value));
    if (value == 1) {
      final stop = _stopPencil();
      _enqueue(() => stop);
    } else if (!(audio is StartupPencilMotionPort &&
            (audio as StartupPencilMotionPort).motionDriven) &&
        value >= pencilFadeStartProgress &&
        !_pencilFadeRequested) {
      _pencilFadeRequested = true;
      final stop = _stopPencil(immediately: false);
      _enqueue(() => stop);
    }
    // Progress reaching1 does not prove that the full stroke's frame has
    // been submitted. Only the view's post-frame completion may transition.
  }

  /// Called after the complete composition's framework frame, never merely
  /// because the clock or preparation reached its endpoint.
  void completeMotion() {
    if (_closing || !state.presented || state.motionDone) return;
    emit(state.copyWith(progress: 1, motionDone: true));
    final stop = _stopPencil();
    _enqueue(() => stop);
    _transitionIfReady();
  }

  void _preparationChanged(StartupState startup) {
    if (_closing) return;
    final failed = startup.status == StartupStatus.failed;
    emit(
      state.copyWith(
        startup: startup,
        progress: failed && state.presented ? 1 : null,
      ),
    );
    if (failed) {
      final stop = _stopPencil();
      _enqueue(() => stop);
    }
    _transitionIfReady();
  }

  void _transitionIfReady() {
    if (_closing || state.transitioned || !state.ready || !state.motionDone) {
      return;
    }
    // Readiness never waits for optional audio/plugin I/O, and an emitted
    // transition is not evidence that its destination has actually painted.
    emit(state.copyWith(transitioned: true));
    final stop = _stopPencil();
    _enqueue(() => stop);
  }

  /// The resource owner sends this once, after the ready destination's frame.
  /// This acknowledgment is independent of preparation and animation timers.
  void confirmReadyPresentation() {
    if (_closing || !state.transitioned || state.readyPresented) return;
    final soundEnabled = state.soundEnabled;
    final soundEpoch = _soundEpoch;
    emit(state.copyWith(readyPresented: true));
    _enqueue(() async {
      await audio.fadeStopPencil();
      if (!_closing &&
          soundEnabled &&
          state.soundEnabled &&
          soundEpoch == _soundEpoch) {
        await audio.playBasmalaOnce();
      }
    });
  }

  void _enqueuePencil() => _enqueue(() async {
    if (!_closing &&
        state.soundEnabled &&
        !state.motionDone &&
        (state.progress < pencilFadeStartProgress ||
            (audio is StartupPencilMotionPort &&
                (audio as StartupPencilMotionPort).motionDriven)) &&
        state.startup.status != StartupStatus.failed) {
      await audio.startPencil();
    }
  });

  Future<void> setSoundEnabled(bool enabled) async {
    if (_closing || state.soundEnabled == enabled) return;
    if (!enabled) _soundEpoch++;
    emit(state.copyWith(soundEnabled: enabled));
    // Mute is submitted immediately: the service invalidates any pending resume
    // before awaiting its queue. Unmuting never replays the completed opening.
    final audioChange = _changeAudioEnabled(enabled);
    _enqueue(() => audioChange);
    if (enabled && !state.motionDone && state.presented) _enqueuePencil();
    _saveTail = _saveTail.then((_) async {
      try {
        await saveSoundEnabled?.call(enabled);
      } catch (_) {
        // Persistence failure must not block starting the editor or audio mute.
      }
    });
    await _saveTail;
  }

  Future<void> _stopPencil({bool immediately = true}) async {
    try {
      await audio.fadeStopPencil(immediately: immediately);
    } catch (_) {
      // Call immediately so the service invalidates any pending pencil start;
      // actual stop remains serialized by the service, not by presentation.
    }
  }

  Future<void> _changeAudioEnabled(bool enabled) async {
    try {
      await audio.setEnabled(enabled);
    } catch (_) {
      // An unavailable optional plugin must not block the intro or its close.
    }
  }

  void _enqueue(Future<void> Function() operation) {
    _audioTail = _audioTail.then((_) async {
      try {
        await operation();
      } catch (_) {
        // Optional audio cannot turn successful preparation into a failure.
      }
    });
  }

  @override
  Future<void> close() async {
    if (_closing) return;
    _closing = true;
    await _subscription.cancel();
    // Immediately invalidates a service's in-flight start, then serially stops.
    final mute = _changeAudioEnabled(false);
    _enqueue(() => mute);
    _enqueue(audio.fadeStopPencil);
    await _audioTail;
    await _saveTail;
    await super.close();
  }
}
