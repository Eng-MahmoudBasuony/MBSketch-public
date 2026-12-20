import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/trace_finish.dart';
import 'package:mbsketch/features/automation/data/visual_separation.dart';
import 'package:mbsketch/features/automation/domain/drawing_style.dart';
import 'package:mbsketch/features/automation/domain/tracing/separate_artwork.dart';

import 'trace_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ArtworkStore store;
  const settings = ProjectSettings();
  setUp(() {
    store = ArtworkStore();
    addTearDown(store.dispose);
  });
  Future<ScenePlan> build(List<Graphic> layers) =>
      ScenePlan.build(Scene(graphics: layers), settings, store);
  test('nested SVG produces two independently placed layers and retains placement after save', () async {
    final g = Graphic(
      width: 200,
      height: 100,
      delay: .4,
      duration: 3,
      svg: '''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 200 100" width="200" height="100">
    <g transform="translate(5 5)"><circle cx="20" cy="25" r="15" fill="#123456"/>
    <g transform="translate(135 0)"><rect x="10" y="10" width="20" height="20" fill="#112233"/></g></g></svg>''',
    );
    final old = await build([g]);
    final result = await separateArtwork(
      old.graphics.single,
      store,
      settings,
      {'separate': 'local', 'keepColor': false},
      () => true,
      null,
    );
    expect(result.layers, hasLength(2));
    expect(result.layers.first.id, g.id);
    expect(
      result.layers.first.rect.right,
      lessThan(result.layers.last.rect.left),
    );
    expect(result.layers.first.delay, .4);
    final doc = DoodleProject(scenes: [Scene(graphics: result.layers)]);
    final restored = DoodleProject.decode(doc.encode());
    final after = await build(restored.scenes.first.graphics);
    expect(after.duration, closeTo(old.duration, 1e-6));
    for (final layer in after.graphics) {
      expect(layer.pacing, isNotNull);
      expect(DrawingStyle(layer, settings).canStyle, isTrue);
    }
  });
  test(
    'flat image retains original pixels after fade and guides when hidden',
    () async {
      final g = await traceFixture();
      final before = await build([g]);
      final result = await separateArtwork(
        before.graphics.first,
        store,
        settings,
        {'separate': 'local'},
        () => true,
        null,
      );
      final after = await build(result.layers);
      expect(after.duration, closeTo(before.duration, 1e-6));
      double opacity(Iterable<GraphicPlan> layers) =>
          guideOpacity(after.graphics.first, layers, after.duration, false);
      expect(opacity(after.graphics), 0);
      expect(opacity(after.graphics.take(1)), 1);
      Future<List<int>> pixels(ScenePlan scene) async {
        final recorder = PictureRecorder();
        DoodleRenderer(store).paintInk(
          Canvas(recorder),
          settings,
          scene.paintOrder,
          scene.duration,
        );
        final picture = recorder.endRecording();
        final image = await picture.toImage(960, 540);
        final bytes = await image.toByteData();
        image.dispose();
        picture.dispose();
        return bytes!.buffer.asUint8List();
      }

      expect(await pixels(after), orderedEquals(await pixels(before)));
    },
  );
  test('visual mode needs permission and rejects remote markup', () async {
    final plan = await build([await traceFixture()]);
    final layer = plan.graphics.single;
    const args = {'separate': 'visual'};
    await expectLater(
      separateArtwork(layer, store, settings, args, () => true, null),
      throwsA(
        isA<EditFailure>().having(
          (e) => e.code,
          'code',
          'VISUAL_PERMISSION_REQUIRED',
        ),
      ),
    );
    await expectLater(
      separateArtwork(
        layer,
        store,
        settings,
        args,
        () => true,
        (_, _, _, _) async => [
          (name: 'test', paths: ['M 0 0 L 2 3 </path>']),
        ],
      ),
      throwsA(isA<EditFailure>()),
    );
  });
  test('split compound moves and keep silhouettes before detail', () {
    final parts = decodeParts({
      'objects': [
        {
          'name': 'a',
          'paths': ['M 0 0 L 1 1 M 5 5 L 6 6', 'M 2 2 L 3 3'],
        },
        {
          'name': 'b',
          'paths': ['M 7 7 L 8 8'],
        },
      ],
    }, 3);
    expect(parts.first.paths, ['M 0 0 L 1 1', 'M 5 5 L 6 6']);
    expect(parts.last.paths.single, 'M 7 7 L 8 8');
  });
}
