import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/media/waveform_cubit.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/waveform.dart';
import 'package:mbsketch/features/automation/data/visual_narration.dart';
import 'package:mbsketch/features/automation/data/visual_sheet.dart';
import 'package:mbsketch/features/automation/domain/drawing_style.dart';
import 'package:mbsketch/features/automation/domain/narration/sync_narration.dart';
import 'package:mbsketch/features/automation/domain/narration/visual_sequence.dart';

import 'narration_sync_test.dart' show audio, line;
import 'speech_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const settings = ProjectSettings();
  const visual = {'visual': true};
  late ArtworkStore store;
  late WaveformRepository repo;
  late ScenePlan plan;
  final graphic = line();
  setUp(() async {
    store = ArtworkStore();
    addTearDown(store.dispose);
    repo = WaveformRepository(
      decode: (_) async => Waveform(List.filled(150, .8), 3),
    );
    plan = await ScenePlan.build(
      Scene(graphics: [graphic], audioClips: [audio]),
      settings,
      store,
    );
  });
  Matcher error(String code) =>
      throwsA(isA<EditFailure>().having((e) => e.code, 'code', code));

  test('automatic mode cannot enable sharing or mix in manual links', () async {
    for (final (request, code) in [
      (visual, 'VISUAL_PERMISSION_REQUIRED'),
      ({...visual, 'targets': []}, 'INVALID_WORD_TARGETS'),
      ({'visual': 'true'}, 'INVALID_WORD_TARGETS'),
    ]) {
      await expectLater(
        syncNarration(
          plan,
          settings,
          null,
          () => true,
          repository: repo,
          semantic: request,
          speech: () => throw StateError('must not transcribe'),
        ),
        error(code),
      );
    }
  });

  test(
    'visual tile can address the later mention on an unnamed layer',
    () async {
      final sync = await syncNarration(
        plan,
        settings,
        null,
        () => true,
        repository: repo,
        semantic: visual,
        speech: SpeechFixture.new,
        match: (layers, words, current) async {
          final sheet = await VisualSheet.render(layers);
          expect(sheet.png.take(4), [137, 80, 78, 71]);
          expect(sheet.targets.single, (id: graphic.id, stroke: 1));
          return decodeVisualMatches(
            {
              'links': [
                {'tile': 1, 'word': 5},
              ],
            },
            sheet.targets,
            words.length,
          );
        },
      );
      expect(sync.details['visualTargets'], 1);
      expect(sync.details['unmatchedCount'], 0);
      expect(sync.details.toString(), isNot(contains('خادم')));
      final after = await ScenePlan.build(sync.scene, settings, store);
      expect(after.graphics.single.start, closeTo(1.9, 1e-6));
      expect(sync.scene.audioClips.single, same(audio));
    },
  );

  test('discard results if the project changed while matching', () async {
    var current = true;
    final engine = SpeechFixture();
    await expectLater(
      syncNarration(
        plan,
        settings,
        null,
        () => current,
        repository: repo,
        semantic: visual,
        speech: () => engine,
        match: (layers, words, valid) async {
          current = false;
          return {(id: graphic.id, stroke: 1): 2};
        },
      ),
      error('STALE_CONTEXT'),
    );
    expect(engine.closed, isTrue);
  });

  test(
    'reject unknown tiles, duplicate links, fabricated words and empty answers',
    () {
      final tiles = [(id: 'one', stroke: 1), (id: 'one', stroke: 2)];
      Map<String, num> link(num tile, num word) => {'tile': tile, 'word': word};
      for (final links in [
        [link(1, 2), link(1, 2)],
        [link(0, 1)],
        [link(3, 1)],
        [link(1, 3)],
        [link(1, 1.4)],
      ]) {
        expect(
          () => decodeVisualMatches({'links': links}, tiles, 2),
          error('INVALID_VISUAL_MATCH'),
        );
      }
      expect(
        () => decodeVisualMatches({'links': []}, tiles, 2),
        error('NO_VISUAL_MATCH'),
      );
    },
  );
  test('retain more feasible concepts without reversing the pen', () {
    expect(visualSequence([3, 1, 2, 4], 5, .1), {1, 2, 3});
    expect(visualSequence([null, .01, 1, 1.01, 2], 3, .1, strokes: true), {
      2,
      4,
    });
    expect(visualSequence([.8, .4, null], 1, .25), {1});
  });
}
