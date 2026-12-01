import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/startup/data/startup_intro_audio.dart';

import 'startup_audio_lifetime_fake.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'already in-flight immediate silence drains before native retirement',
    () async {
      final result = await inFlightSilenceBeforeRetirement();
      expect(result.retiredBeforeSilenceCompleted, false);
      expect(result.invalidVolumes, 0);
    },
  );
  test(
    'actual endpoint complete transition never addresses retired player',
    () async {
      expect(await consumerEndpointDuringDisposal(), 0);
    },
  );
  test('stop success dispose failure retains cleanup ownership', () async {
    final player = LifetimeOpeningPlayer(blockDispose: false)
      ..failDisposeTimes = 1;
    final service = StartupIntroAudio(
      createPlayer: () => player,
      loadSource: (_) async => AssetSource('qa-pencil'),
      delay: (_) async {},
    );
    await service.startPencil();
    await service.fadeStopPencil(immediately: true);
    expect(player.nativeAlive, true);
    expect(player.disposals, 1);
    await service.dispose();
    expect(player.disposals, 2);
    expect(player.nativeAlive, false);
  });
  test('failed stop and dispose cannot overlap basmala', () async {
    final player = LifetimeOpeningPlayer(blockDispose: false)
      ..failStop = true
      ..failDisposeTimes = 2;
    var creations = 0;
    final service = StartupIntroAudio(
      createPlayer: () {
        creations++;
        return player;
      },
      loadSource: (_) async => AssetSource('qa-pencil'),
      delay: (_) async {},
    );
    await service.startPencil();
    await service.fadeStopPencil(immediately: true);
    await service.playBasmalaOnce();
    expect(creations, 1);
    expect(player.resumes, 1);
    expect(player.nativeAlive, true);
    player.failStop = false;
    await service.dispose();
    expect(player.nativeAlive, false);
  });
  test(
    'repeated late silence never addresses a retired native player',
    () async {
      final result = await repeatedStopDuringNativeDisposal(
        gateSilence: true,
        closeOwner: true,
      );
      expect(result.resumes, 1);
      expect(result.disposals, 1);
      expect(result.invalidVolumes, 0);
      expect(result.warnings, isEmpty);
    },
  );
}
