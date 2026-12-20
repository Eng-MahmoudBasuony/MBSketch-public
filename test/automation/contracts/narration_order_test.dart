import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/media/waveform_cubit.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/waveform.dart';
import 'package:mbsketch/features/automation/domain/drawing_style.dart';
import 'package:mbsketch/features/automation/domain/narration/narration_services.dart';
import 'package:mbsketch/features/automation/domain/narration/sync_narration.dart';

import 'narration_sync_test.dart' show audio, line;
import 'speech_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const settings = ProjectSettings();
  const input = {'visual': true, 'reorder': true};
  const svg = '''<svg xmlns="http://www.w3.org/2000/svg" width="100" height="100" viewBox="0 0 100 100" data-mbsketch-reveal="centerline" data-mbsketch-viewport="source">
  <path d="M 5 50 L 95 50" fill="none" stroke="#112233" stroke-width="3"/>
  <path d="M 50 5 L 50 95" fill="none" stroke="#998877" stroke-width="3"/>
  </svg>''';
  late ArtworkStore store;
  late WaveformRepository repo;
  final drawing = Graphic(svg: svg, name: 'Cross');
  final hidden = Graphic(visible: false);
  final other = line();
  final scene = Scene(graphics: [drawing, hidden, other], audioClips: [audio]);
  late ScenePlan plan;
  setUp(() async {
    store = ArtworkStore();
    addTearDown(store.dispose);
    repo = WaveformRepository(
      decode: (_) async => Waveform(List.filled(150, .8), 3),
    );
    plan = await ScenePlan.build(scene, settings, store);
  });

  Future<Map<Target, int>> links(layers, words, current) async => {
    (id: drawing.id, stroke: 1): 4,
    (id: drawing.id, stroke: 2): 0,
    (id: other.id, stroke: 1): 3,
  };
  test(
    'separate, interleave and preserve original compositing after save',
    () async {
      final sync = await syncNarration(
        plan,
        settings,
        null,
        () => true,
        store: store,
        repository: repo,
        speech: SpeechFixture.new,
        semantic: input,
        match: links,
      );
      expect(sync.details['unmatchedCount'], 0);
      expect(sync.details['parts'], hasLength(2));
      expect(sync.scene.graphics[1], same(hidden));
      expect(scene.graphics.first.svg, svg);
      expect(sync.scene.audioClips.single, same(audio));
      final saved = DoodleProject.decode(
        DoodleProject(scenes: [sync.scene]).encode(),
      );
      final after = await ScenePlan.build(saved.scenes.single, settings, store);
      expect(after.graphics.map((l) => l.graphic.id).toSet(), hasLength(3));
      expect(after.graphics.first.graphic.svg, contains('#998877'));
      expect(after.graphics.first.graphic.svg, isNot(contains('#112233')));
      expect(after.graphics.last.graphic.id, drawing.id);
      expect(after.paintOrder.first.graphic.id, drawing.id);
      expect(after.paintOrder.last.graphic.id, other.id);
      for (final (i, t) in [.6, 1.2, 1.9].indexed) {
        expect(after.graphics[i].start, closeTo(t, 1e-6));
      }
    },
  );
  test('original mode keeps layer order and source intact', () async {
    final sync = await syncNarration(
      plan,
      settings,
      null,
      () => true,
      repository: repo,
      speech: SpeechFixture.new,
      semantic: {'visual': true},
      match: links,
    );
    expect(
      sync.scene.graphics.map((g) => g.id),
      scene.graphics.map((g) => g.id),
    );
    expect(sync.scene.graphics.first.svg, svg);
  });
  test(
    'reject manual clip boundaries or missing visual mode before analysis',
    () async {
      for (final (groups, request) in [
        (<int>[2], input),
        (null, {'reorder': true}),
      ]) {
        await expectLater(
          syncNarration(
            plan,
            settings,
            groups,
            () => true,
            store: store,
            repository: repo,
            speech: () => throw StateError('unexpected'),
            semantic: request,
          ),
          throwsA(
            isA<EditFailure>().having(
              (e) => e.code,
              'code',
              groups == null
                  ? 'INVALID_WORD_TARGETS'
                  : 'REORDER_REQUIRES_AUTO_GROUPS',
            ),
          ),
        );
      }
    },
  );
}
