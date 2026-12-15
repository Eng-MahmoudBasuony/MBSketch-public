import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/startup/presentation/startup/startup_cubit.dart';
import 'package:mbsketch/features/startup/presentation/startup/startup_intro_cubit.dart';

class IntroAudio implements StartupIntroAudioPort {
  final events = <String>[];
  final stopModes = <bool>[];
  Completer<void>? starting;
  bool throwAudio = false;
  @override
  Future<void> startPencil() async {
    events.add('pencil');
    await starting?.future;
    if (throwAudio) throw StateError('optional plugin failed');
  }

  @override
  Future<void> fadeStopPencil({bool immediately = false}) async {
    events.add('stop');
    stopModes.add(immediately);
  }

  @override
  Future<void> playBasmalaOnce() async {
    events.add('basmala');
  }

  @override
  Future<void> setEnabled(bool enabled) async {
    events.add('enabled:$enabled');
  }
}

Future<void> flush() => Future<void>.delayed(Duration.zero);

void main() {
  test('fast readiness waits for one cycle; progress is monotonic and transition one-shot', () async {
    final startup = StartupCubit((_) async {});
    final audio = IntroAudio();
    final intro = StartupIntroCubit(startup: startup, audio: audio);
    await startup.start();
    await flush();
    intro.beginPresentation(reduceMotion: false);
    await flush();
    expect(intro.state.ready, true);
    expect(intro.state.transitioned, false);
    intro.updateProgress(.5);
    intro.updateProgress(.2);
    intro.updateProgress(double.nan);
    expect(intro.state.progress, .5);
    intro.updateProgress(1);
    expect(intro.state.progress, 1);
    expect(intro.state.motionDone, false);
    expect(intro.state.transitioned, false);
    intro.completeMotion();
    intro.completeMotion();
    intro.beginPresentation(reduceMotion: false);
    await flush();
    expect(intro.state.transitioned, true);
    expect(intro.state.readyPresented, false);
    expect(audio.events, isNot(contains('basmala')));
    intro.confirmReadyPresentation();
    intro.confirmReadyPresentation();
    await flush();
    expect(intro.state.readyPresented, true);
    expect(audio.events.where((e) => e == 'pencil').length, 1);
    expect(audio.events.where((e) => e == 'basmala').length, 1);
    expect(audio.events.last, 'basmala');
    await intro.close();
    await startup.close();
  });

  test(
    'pencil fades during the final segment and silences at the endpoint',
    () async {
      final startup = StartupCubit((_) async {});
      final audio = IntroAudio();
      final intro = StartupIntroCubit(startup: startup, audio: audio);
      await startup.start();
      await flush();
      intro.beginPresentation(reduceMotion: false);
      await flush();
      intro.updateProgress(StartupIntroCubit.pencilFadeStartProgress);
      await flush();
      expect(audio.stopModes, [false]);
      intro.updateProgress(.99);
      await flush();
      expect(audio.stopModes, [false]);
      intro.updateProgress(1);
      await flush();
      expect(audio.stopModes, [false, true]);
      expect(intro.state.motionDone, false);
      expect(intro.state.transitioned, false);
      expect(audio.events, isNot(contains('basmala')));
      await intro.close();
      await startup.close();
    },
  );

  test(
    'slow preparation holds final without replay and stops before basmala',
    () async {
      final gate = Completer<void>();
      final startup = StartupCubit((_) => gate.future);
      final audio = IntroAudio();
      final intro = StartupIntroCubit(startup: startup, audio: audio);
      intro.beginPresentation(reduceMotion: false);
      final preparing = startup.start();
      await flush();
      intro.updateProgress(1);
      expect(intro.state.motionDone, false);
      intro.completeMotion();
      await flush();
      expect(intro.state.motionDone, true);
      expect(intro.state.transitioned, false);
      expect(audio.events, isNot(contains('basmala')));
      gate.complete();
      await preparing;
      await flush();
      expect(intro.state.transitioned, true);
      expect(audio.events, isNot(contains('basmala')));
      intro.confirmReadyPresentation();
      await flush();
      expect(audio.events.where((e) => e == 'pencil').length, 1);
      expect(
        audio.events.indexOf('stop'),
        lessThan(audio.events.indexOf('basmala')),
      );
      await intro.close();
      await startup.close();
    },
  );

  test(
    'failure finalizes cycle; Retry does not replay pencil or repeat basmala',
    () async {
      var failed = false;
      final startup = StartupCubit((_) async {
        if (!failed) {
          failed = true;
          throw StateError('prepare');
        }
      });
      final audio = IntroAudio();
      final intro = StartupIntroCubit(startup: startup, audio: audio);
      intro.beginPresentation(reduceMotion: false);
      await flush();
      await startup.start();
      await flush();
      expect(intro.state.error, contains('prepare'));
      expect(intro.state.motionDone, false);
      intro.completeMotion();
      expect(intro.state.motionDone, true);
      expect(intro.state.transitioned, false);
      await startup.start();
      await flush();
      expect(intro.state.error, null);
      expect(intro.state.transitioned, true);
      expect(audio.events, isNot(contains('basmala')));
      intro.confirmReadyPresentation();
      await flush();
      expect(audio.events.where((e) => e == 'pencil').length, 1);
      expect(audio.events.where((e) => e == 'basmala').length, 1);
      await intro.close();
      await startup.close();
    },
  );

  test(
    'reduce motion is static, no pencil, and still waits for actual readiness',
    () async {
      final gate = Completer<void>();
      final startup = StartupCubit((_) => gate.future);
      final audio = IntroAudio();
      final intro = StartupIntroCubit(startup: startup, audio: audio);
      intro.beginPresentation(reduceMotion: true);
      expect(intro.state.progress, 1);
      expect(intro.state.transitioned, false);
      final preparing = startup.start();
      gate.complete();
      await preparing;
      await flush();
      expect(intro.state.transitioned, true);
      expect(audio.events, isNot(contains('basmala')));
      intro.confirmReadyPresentation();
      await flush();
      expect(audio.events, isNot(contains('pencil')));
      expect(audio.events.where((e) => e == 'basmala').length, 1);
      await intro.close();
      await startup.close();
    },
  );

  test(
    'mute persistence is serial; unmute after completion does not replay',
    () async {
      final startup = StartupCubit((_) async {});
      final audio = IntroAudio();
      final saves = <bool>[];
      final intro = StartupIntroCubit(
        startup: startup,
        audio: audio,
        soundEnabled: false,
        saveSoundEnabled: (enabled) async {
          saves.add(enabled);
        },
      );
      intro.beginPresentation(reduceMotion: true);
      await startup.start();
      await flush();
      intro.confirmReadyPresentation();
      await flush();
      expect(intro.state.readyPresented, true);
      expect(audio.events, isNot(contains('basmala')));
      await intro.setSoundEnabled(true);
      await intro.setSoundEnabled(false);
      await intro.setSoundEnabled(true);
      await flush();
      expect(saves, [true, false, true]);
      expect(audio.events, isNot(contains('basmala')));
      await intro.close();
      await startup.close();
    },
  );

  test(
    'close during pending start prevents queued basmala and borrows startup',
    () async {
      final startup = StartupCubit((_) async {});
      final audio = IntroAudio()..starting = Completer<void>();
      final intro = StartupIntroCubit(startup: startup, audio: audio);
      intro.beginPresentation(reduceMotion: false);
      await flush();
      await startup.start();
      intro.completeMotion();
      intro.confirmReadyPresentation();
      final closing = intro.close();
      audio.starting!.complete();
      await closing;
      expect(audio.events, isNot(contains('basmala')));
      expect(startup.isClosed, false);
      await startup.close();
    },
  );

  test('mute/unmute invalidates a queued transition sound', () async {
    final startup = StartupCubit((_) async {});
    final audio = IntroAudio()..starting = Completer<void>();
    final intro = StartupIntroCubit(startup: startup, audio: audio);
    intro.beginPresentation(reduceMotion: false);
    await flush();
    await startup.start();
    intro.completeMotion();
    intro.confirmReadyPresentation();
    await intro.setSoundEnabled(false);
    await intro.setSoundEnabled(true);
    audio.starting!.complete();
    await flush();
    expect(intro.state.transitioned, true);
    expect(audio.events, isNot(contains('basmala')));
    await intro.close();
    await startup.close();
  });

  test('early acknowledgment ignored; close before destination frame never plays basmala', () async {
    final startup = StartupCubit((_) async {});
    final audio = IntroAudio();
    final intro = StartupIntroCubit(startup: startup, audio: audio);
    intro.confirmReadyPresentation();
    expect(intro.state.readyPresented, false);
    intro.beginPresentation(reduceMotion: true);
    await startup.start();
    await flush();
    expect(intro.state.transitioned, true);
    expect(audio.events, isNot(contains('basmala')));
    await intro.close();
    intro.confirmReadyPresentation();
    expect(audio.events, isNot(contains('basmala')));
    await startup.close();
  });

  test('immediate close cannot re-enable an unpresented opening', () async {
    final startup = StartupCubit((_) async {});
    final audio = IntroAudio();
    final intro = StartupIntroCubit(startup: startup, audio: audio);
    await intro.close();
    expect(audio.events, ['enabled:false', 'stop']);
    await startup.close();
  });

  test(
    'motion completion immediately invalidates a pending audio start',
    () async {
      final startup = StartupCubit((_) async {});
      final audio = IntroAudio()..starting = Completer<void>();
      final intro = StartupIntroCubit(startup: startup, audio: audio);
      intro.beginPresentation(reduceMotion: false);
      await flush();
      intro.completeMotion();
      expect(audio.events, contains('stop'));
      audio.starting!.complete();
      await intro.close();
      await startup.close();
    },
  );

  test('optional audio failure cannot block editor readiness', () async {
    final startup = StartupCubit((_) async {});
    final audio = IntroAudio()..throwAudio = true;
    final intro = StartupIntroCubit(startup: startup, audio: audio);
    intro.beginPresentation(reduceMotion: false);
    await flush();
    await startup.start();
    intro.completeMotion();
    await flush();
    expect(intro.state.transitioned, true);
    await intro.close();
    await startup.close();
  });
}
