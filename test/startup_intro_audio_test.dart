import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:audioplayers_platform_interface/audioplayers_platform_interface.dart';
import 'package:mbsketch/features/startup/presentation/startup/startup_cubit.dart';
import 'package:mbsketch/features/startup/presentation/startup/startup_intro_cubit.dart';

import 'template_addition_workflow_test.dart' show TemplatePreparedAudio;
import 'preview_start_widget_test.dart' show SilentAudioGlobal;

import 'package:mbsketch/features/startup/data/startup_intro_audio.dart';

class OpeningPlayer implements AudioPlayer {
  OpeningPlayer(this.name, this.events);
  final String name;
  final List<String> events;
  final volumes = <double>[];
  Completer<void>? sourceGate;
  bool failStop = false, failDispose = false;
  int resumes = 0, disposals = 0;
  @override
  Future<void> setSource(Source source) async {
    events.add('$name:source');
    await sourceGate?.future;
  }

  @override
  Future<void> setVolume(double volume) async {
    volumes.add(volume);
  }

  @override
  Future<void> setReleaseMode(ReleaseMode mode) async {
    events.add('$name:$mode');
  }

  @override
  Future<void> resume() async {
    resumes++;
    events.add('$name:resume');
  }

  @override
  Future<void> stop() async {
    events.add('$name:stop');
    if (failStop) throw StateError('stop');
  }

  @override
  Future<void> dispose() async {
    disposals++;
    events.add('$name:dispose');
    if (failDispose) throw StateError('dispose');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class OpeningTransport extends TemplatePreparedAudio {
  final resumed = <String>[];
  var positions = 0;
  @override
  Future<void> resume(String id) async {
    resumed.add(id);
  }

  @override
  Future<int?> getCurrentPosition(String id) async {
    positions++;
    return 0;
  }
}

Future<void> flush() => Future<void>.delayed(Duration.zero);
Source source() => BytesSource(Uint8List.fromList([1, 2, 3]));

void main() {
  for (final closeMode in ['mute', 'close']) {
    testWidgets(
      'real opening players do not poll frames during playback or after $closeMode',
      (tester) async {
        final previous = AudioplayersPlatformInterface.instance;
        final previousGlobal = GlobalAudioplayersPlatformInterface.instance;
        final transport = OpeningTransport();
        AudioplayersPlatformInterface.instance = transport;
        GlobalAudioplayersPlatformInterface.instance = SilentAudioGlobal();
        late final StartupIntroAudio service;
        late final StartupCubit startup;
        late final StartupIntroCubit intro;
        Future<void> untilResumed(int count) async {
          for (var i = 0; i < 100 && transport.resumed.length < count; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 1));
          }
          expect(transport.resumed.length, count);
        }

        try {
          await tester.pumpWidget(const SizedBox());
          await tester.runAsync(() async {
            // Keep transport preparation and its serial futures in one async zone.
            service = StartupIntroAudio(
              loadSource: (_) async => source(),
              delay: (_) async {},
            );
            startup = StartupCubit((_) async {});
            intro = StartupIntroCubit(startup: startup, audio: service);
            intro.beginPresentation(reduceMotion: false);
            await untilResumed(1);
          });
          expect(
            tester.binding.transientCallbackCount,
            0,
            reason: 'Opening audio has no position consumers; pencil must not install a frame poller',
          );
          await tester.runAsync(() async {
            await startup.start();
            await flush();
            intro.completeMotion();
            intro.confirmReadyPresentation();
            await untilResumed(2);
          });
          expect(
            tester.binding.transientCallbackCount,
            0,
            reason: 'Basmala must not install a frame poller',
          );
          await tester.pump(const Duration(milliseconds: 100));
          expect(transport.positions, 0);
          await tester.runAsync(() async {
            if (closeMode == 'mute') await intro.setSoundEnabled(false);
            await intro.close();
            await service.dispose();
            await startup.close();
          });
          expect(tester.binding.transientCallbackCount, 0);
          expect(transport.events, isEmpty);
          expect(transport.disposed, 2);
          expect(tester.takeException(), isNull);
        } finally {
          await tester.runAsync(() async {
            await intro.close();
            await service.dispose();
            await startup.close();
          });
          AudioplayersPlatformInterface.instance = previous;
          GlobalAudioplayersPlatformInterface.instance = previousGlobal;
        }
      },
    );
  }

  test(
    'bounded fades and serialized pencil stop precede approved basmala level',
    () async {
      final events = <String>[];
      final players = <OpeningPlayer>[];
      final assets = <String>[];
      final delays = <Duration>[];
      final service = StartupIntroAudio(
        createPlayer: () {
          final p = OpeningPlayer('${players.length}', events);
          players.add(p);
          return p;
        },
        loadSource: (asset) async {
          assets.add(asset);
          return source();
        },
        delay: (duration) async {
          delays.add(duration);
        },
      );
      await service.startPencil();
      expect(players.single.volumes, [0, .045, .09, .135, .18]);
      await service.playBasmalaOnce();
      await service.playBasmalaOnce();
      expect(assets, [
        StartupIntroAudio.pencilAsset,
        StartupIntroAudio.basmalaAsset,
      ]);
      expect(players.length, 2);
      expect(events.indexOf('0:stop'), lessThan(events.indexOf('1:resume')));
      expect(events.indexOf('0:dispose'), lessThan(events.indexOf('1:resume')));
      expect(players[1].volumes, [.65]);
      expect(delays.length, StartupIntroAudio.fadeSteps * 2);
      expect(delays, everyElement(StartupIntroAudio.fadeStepDuration));
      await service.dispose();
      expect(players.map((p) => p.disposals), [1, 1]);
      await service.dispose();
      expect(players.map((p) => p.disposals), [1, 1]);
    },
  );

  test('immediate endpoint silences a pending fade-out without later volume increase', () async {
    final player = OpeningPlayer('p', []);
    final gate = Completer<void>();
    var fadingOut = false;
    final service = StartupIntroAudio(
      loadSource: (_) async => source(),
      createPlayer: () => player,
      delay: (_) => fadingOut ? gate.future : Future.value(),
    );
    await service.startPencil();
    fadingOut = true;
    final fading = service.fadeStopPencil();
    await flush();
    expect(player.volumes.last, .135);
    final stopping = service.fadeStopPencil(immediately: true);
    expect(
      player.volumes.last,
      0,
      reason: 'Silence must be issued without waiting for the old fade queue',
    );
    final silenceIndex = player.volumes.length - 1;
    gate.complete();
    await fading;
    await stopping;
    expect(player.volumes.skip(silenceIndex), everyElement(0));
    expect(player.disposals, 1);
    await service.dispose();
  });

  test('immediate endpoint invalidates pending fade-in before any later louder step', () async {
    final player = OpeningPlayer('p', []);
    final gate = Completer<void>();
    var delayCalls = 0;
    final service = StartupIntroAudio(
      loadSource: (_) async => source(),
      createPlayer: () => player,
      delay: (_) => ++delayCalls == 2 ? gate.future : Future.value(),
    );
    final starting = service.startPencil();
    await flush();
    expect(player.volumes.last, .045);
    final stopping = service.fadeStopPencil(immediately: true);
    expect(player.volumes.last, 0);
    final silenceIndex = player.volumes.length - 1;
    gate.complete();
    await starting;
    await stopping;
    expect(player.volumes.skip(silenceIndex), everyElement(0));
    expect(player.disposals, 1);
    await service.dispose();
  });

  test(
    'immediate endpoint invalidates a pending asset load without late resume',
    () async {
      final gate = Completer<Source>();
      final players = <OpeningPlayer>[];
      final service = StartupIntroAudio(
        loadSource: (_) => gate.future,
        createPlayer: () {
          final player = OpeningPlayer('p', []);
          players.add(player);
          return player;
        },
      );
      final starting = service.startPencil();
      await flush();
      final stopping = service.fadeStopPencil(immediately: true);
      gate.complete(source());
      await starting;
      await stopping;
      expect(players, isEmpty);
      await service.dispose();
    },
  );

  test(
    'stop invalidates late pencil asset load and no player resumes',
    () async {
      final gate = Completer<Source>();
      final players = <OpeningPlayer>[];
      final service = StartupIntroAudio(
        loadSource: (_) => gate.future,
        createPlayer: () {
          final p = OpeningPlayer('p', []);
          players.add(p);
          return p;
        },
      );
      final starting = service.startPencil();
      await flush();
      final stopping = service.fadeStopPencil();
      gate.complete(source());
      await starting;
      await stopping;
      expect(players, isEmpty);
      await service.dispose();
    },
  );

  test('close after player source preparation cannot resume late', () async {
    final player = OpeningPlayer('p', [])..sourceGate = Completer<void>();
    final service = StartupIntroAudio(
      loadSource: (_) async => source(),
      createPlayer: () => player,
    );
    final starting = service.startPencil();
    await flush();
    final disposing = service.dispose();
    player.sourceGate!.complete();
    await starting;
    await disposing;
    expect(player.resumes, 0);
    expect(player.disposals, 1);
  });

  test('mute then unmute cannot resume a stale basmala preparation', () async {
    final gate = Completer<Source>();
    final players = <OpeningPlayer>[];
    final service = StartupIntroAudio(
      loadSource: (_) => gate.future,
      createPlayer: () {
        final p = OpeningPlayer('p', []);
        players.add(p);
        return p;
      },
    );
    final playing = service.playBasmalaOnce();
    await flush();
    final muting = service.setEnabled(false);
    final unmuting = service.setEnabled(true);
    gate.complete(source());
    await playing;
    await muting;
    await unmuting;
    await service.playBasmalaOnce();
    expect(players, isEmpty);
    await service.dispose();
  });

  test(
    'dispose while basmala source is pending prevents late creation',
    () async {
      final gate = Completer<Source>();
      var creations = 0;
      final service = StartupIntroAudio(
        loadSource: (_) => gate.future,
        createPlayer: () {
          creations++;
          return OpeningPlayer('p', []);
        },
      );
      final playing = service.playBasmalaOnce();
      await flush();
      final closing = service.dispose();
      gate.complete(source());
      await playing;
      await closing;
      expect(creations, 0);
    },
  );

  test('failed stop and disposal forbid overlapping basmala', () async {
    final player = OpeningPlayer('p', [])
      ..failStop = true
      ..failDispose = true;
    var creations = 0;
    final service = StartupIntroAudio(
      loadSource: (_) async => source(),
      delay: (_) async {},
      createPlayer: () {
        creations++;
        return player;
      },
    );
    await service.startPencil();
    await service.playBasmalaOnce();
    expect(creations, 1);
    expect(player.resumes, 1);
    player.failStop = player.failDispose = false;
    await service.dispose();
  });

  test(
    'optional source failure is caught and subsequent cleanup remains usable',
    () async {
      final service = StartupIntroAudio(
        loadSource: (_) async => throw StateError('asset'),
      );
      await service.startPencil();
      await service.fadeStopPencil();
      await service.playBasmalaOnce();
      await service.dispose();
    },
  );
}
