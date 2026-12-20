import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/media/waveform_cubit.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/voice_clock.dart';
import 'package:mbsketch/core/rendering/waveform.dart';
import 'package:mbsketch/features/automation/domain/editor_edits.dart';
import 'package:mbsketch/features/automation/domain/narration/sync_narration.dart';

const audio = SceneAudioClip(
  id: 'voice',
  start: .5,
  sourceDuration: 3,
  clip: AudioClip(
    name: 'voice.wav',
    data: 'fixture',
    trimStart: .5,
    trimEnd: 2.5,
  ),
);

Graphic line() => Graphic(
  svg: '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" data-mbsketch-reveal="centerline"><path d="M 0 0 L 100 100" stroke="#123456" stroke-width="3" fill="none"/></svg>',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const settings = ProjectSettings();
  late ArtworkStore store;
  late WaveformRepository repo;
  setUp(() {
    store = ArtworkStore();
    addTearDown(store.dispose);
    repo = WaveformRepository(
      decode: (_) async => Waveform([
        for (var i = 0; i < 150; i++)
          (i >= 25 && i < 35 || i >= 65 && i < 85 || i >= 115 && i < 125)
              ? 0.0
              : .8,
      ], 3),
    );
  });
  test(
    'keeps trim, placement, silence and natural motion across reopening',
    () async {
      final scene = Scene(graphics: [line()], audioClips: [audio]);
      final plan = await ScenePlan.build(scene, settings, store);
      final result = await syncNarration(
        plan,
        settings,
        null,
        () => true,
        repository: repo,
      );
      expect(result.scene.audioClips.single, same(audio));
      final saved = DoodleProject.decode(
        DoodleProject(scenes: [result.scene]).encode(),
      );
      final reopened = await ScenePlan.build(
        saved.scenes.first,
        settings,
        store,
      );
      final g = reopened.graphics.single;
      expect(g.pacing, isNotNull);
      expect(g.start, closeTo(.7, .001));
      expect(g.progress(1.4), closeTo(.5, .001));
      expect(g.progress(1.6), g.progress(1.4));
      expect(g.progress(2.3), 1);
      expect(reopened.duration, greaterThanOrEqualTo(2.5));
      final again = await syncNarration(
        reopened,
        settings,
        null,
        () => true,
        repository: repo,
      );
      expect(again.scene, same(reopened.scene));
    },
  );

  test(
    'maps groups by placement and rejects bad groups, silence and stale work',
    () async {
      final second = SceneAudioClip(
        id: 'later',
        start: 4,
        sourceDuration: 3,
        clip: audio.clip,
      );
      final scene = Scene(
        graphics: [line(), line()],
        audioClips: [second, audio],
      );
      final plan = await ScenePlan.build(scene, settings, store);
      final sync = await syncNarration(
        plan,
        settings,
        [1, 1],
        () => true,
        repository: repo,
      );
      final timed = await ScenePlan.build(sync.scene, settings, store);
      expect(timed.graphics.last.start, closeTo(4.2, .001));
      for (final invalid in [
        [2],
        [0, 2],
        [1, 2],
      ]) {
        await expectLater(
          syncNarration(plan, settings, invalid, () => true, repository: repo),
          throwsA(isA<EditFailure>()),
        );
      }
      final silent = WaveformRepository(
        decode: (_) async => Waveform(List.filled(150, 0), 3),
      );
      await expectLater(
        syncNarration(plan, settings, null, () => true, repository: silent),
        throwsA(isA<EditFailure>()),
      );
      await expectLater(
        syncNarration(plan, settings, null, () => false, repository: repo),
        throwsA(isA<EditFailure>()),
      );
      expect(
        VoiceClock.read({
          'spans': [
            [0, .8],
            [.4, 1],
          ],
        }, 1),
        isNull,
      );
    },
  );
}
