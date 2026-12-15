import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:mbsketch/features/startup/data/startup_intro_audio.dart';
import 'package:mbsketch/features/startup/presentation/startup/startup_cubit.dart';
import 'package:mbsketch/features/startup/presentation/startup/startup_intro_cubit.dart';

class LifetimeOpeningPlayer implements AudioPlayer {
  LifetimeOpeningPlayer({this.blockDispose = true});
  final bool blockDispose;
  bool failStop = false;
  int failDisposeTimes = 0;
  Completer<void>? stopGate;
  final stopWaiting = Completer<void>();
  final resumed = Completer<void>();
  bool nativeAlive = true;
  int invalidVolumes = 0, disposals = 0, stops = 0, resumes = 0;
  final nativeDisposed = Completer<void>();
  final disposeReturn = Completer<void>();
  Completer<void>? volumeGate;
  bool gateNextVolume = false;
  final volumeWaiting = Completer<void>();
  @override
  Future<void> setReleaseMode(ReleaseMode mode) async {}
  @override
  Future<void> setSource(Source source) async {}
  @override
  Future<void> resume() async {
    resumes++;
    if (!resumed.isCompleted) resumed.complete();
  }

  @override
  Future<void> stop() async {
    stops++;
    if (stopGate != null) {
      if (!stopWaiting.isCompleted) stopWaiting.complete();
      await stopGate!.future;
    }
    if (failStop) throw StateError('stop failure');
  }

  @override
  Future<void> setVolume(double value) async {
    if (gateNextVolume) {
      gateNextVolume = false;
      volumeWaiting.complete();
      await volumeGate!.future;
    }
    if (!nativeAlive) {
      invalidVolumes++;
      throw StateError('Native player already disposed');
    }
  }

  @override
  Future<void> dispose() async {
    disposals++;
    if (failDisposeTimes > 0) {
      failDisposeTimes--;
      throw StateError('dispose failure');
    }
    nativeAlive = false;
    if (!nativeDisposed.isCompleted) nativeDisposed.complete();
    if (blockDispose) await disposeReturn.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<
  ({int invalidVolumes, int disposals, int resumes, List<String> warnings})
>
repeatedStopDuringNativeDisposal({
  bool gateSilence = false,
  bool closeOwner = false,
}) async {
  final player = LifetimeOpeningPlayer();
  final service = StartupIntroAudio(
    createPlayer: () => player,
    loadSource: (_) async => AssetSource('qa-pencillifetime'),
    delay: (_) async {},
  );
  final previousPrint = debugPrint;
  final warnings = <String>[];
  debugPrint = (String? text, {int? wrapWidth}) {
    if (text != null) warnings.add(text);
  };
  try {
    await service.startPencil();
    final stopping = service.fadeStopPencil();
    await player.nativeDisposed.future;
    final firstLate = service.fadeStopPencil(immediately: true);
    final secondLate = service.fadeStopPencil(immediately: true);
    final closing = closeOwner ? service.dispose() : Future<void>.value();
    player.disposeReturn.complete();
    await stopping;
    player.volumeGate?.complete();
    await Future.wait([firstLate, secondLate, closing]);
    await service.dispose();
    return (
      invalidVolumes: player.invalidVolumes,
      disposals: player.disposals,
      resumes: player.resumes,
      warnings: warnings,
    );
  } finally {
    debugPrint = previousPrint;
  }
}

Future<int> consumerEndpointDuringDisposal() async {
  final player = LifetimeOpeningPlayer();
  final service = StartupIntroAudio(
    createPlayer: () => player,
    loadSource: (_) async => AssetSource('qa-pencil'),
    delay: (_) async {},
  );
  final startup = StartupCubit((_) async {});
  await startup.start();
  final intro = StartupIntroCubit(startup: startup, audio: service);
  intro.beginPresentation(reduceMotion: false);
  await player.resumed.future;
  final retiring = service.fadeStopPencil();
  await player.nativeDisposed.future;
  intro.updateProgress(1);
  intro.completeMotion();
  intro.completeMotion(); // duplicate remains ignored by consumer
  player.disposeReturn.complete();
  await retiring;
  await intro.close();
  await service.dispose();
  await startup.close();
  return player.invalidVolumes;
}

Future<({int invalidVolumes, bool retiredBeforeSilenceCompleted})>
inFlightSilenceBeforeRetirement() async {
  final player = LifetimeOpeningPlayer();
  final service = StartupIntroAudio(
    createPlayer: () => player,
    loadSource: (_) async => AssetSource('qa-pencil'),
    delay: (_) async {},
  );
  await service.startPencil();
  player.stopGate = Completer<void>();
  final stopping = service.fadeStopPencil();
  await player.stopWaiting.future;
  player.volumeGate = Completer<void>();
  player.gateNextVolume = true;
  final silence = service.fadeStopPencil(immediately: true);
  await player.volumeWaiting.future;
  player.stopGate!.complete();
  await Future<void>.delayed(Duration.zero);
  final premature = !player.nativeAlive;
  player.volumeGate!.complete();
  await player.nativeDisposed.future;
  player.disposeReturn.complete();
  await stopping;
  await silence;
  await service.dispose();
  return (
    invalidVolumes: player.invalidVolumes,
    retiredBeforeSilenceCompleted: premature,
  );
}
