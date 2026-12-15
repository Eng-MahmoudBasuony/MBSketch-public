import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'layer reorder changes drawing timeline, canvas stacking and undo',
    () async {
      final art = ArtworkStore();
      final red = Graphic(
        name: 'red',
        svg: '<svg width="100" height="100"><rect width="100" height="100" fill="red"/></svg>',
        x: 100,
        y: 100,
        duration: 1,
      );
      final blue = Graphic(
        name: 'blue',
        svg: '<svg width="100" height="100"><rect width="100" height="100" fill="blue"/></svg>',
        x: 100,
        y: 100,
        duration: 2,
      );
      final cubit = EditorCubit(
        art,
        project: DoodleProject(
          settings: const ProjectSettings(hand: 4),
          scenes: [
            Scene(graphics: [red, blue]),
          ],
        ),
      );
      await cubit.rebuild();
      Future<List<int>> pixel() async {
        final image = await DoodleRenderer(art)
            .frame(cubit.state.plan!, 10, scale: 1, hideHand: true);
        try {
          final bytes = (await image.toByteData())!.buffer.asUint8List();
          return bytes.sublist(
            (150 * image.width + 150) * 4,
            (150 * image.width + 150) * 4 + 4,
          );
        } finally {
          image.dispose();
        }
      }

      expect(await pixel(), [0, 0, 255, 255]);
      cubit.reorderGraphic(0, 1);
      await cubit.stream.firstWhere((s) => !s.busy);
      expect(cubit.state.scene.graphics.map((g) => g.id), [blue.id, red.id]);
      final plan = cubit.state.plan!.segments.single.plan;
      expect(plan.graphics.first.graphic.id, blue.id);
      expect(plan.graphics.last.start, 2);
      expect(await pixel(), [255, 0, 0, 255]);
      cubit.undo();
      await cubit.stream.firstWhere((s) => !s.busy);
      expect(await pixel(), [0, 0, 255, 255]);
      cubit.updateGraphic(blue.copyWith(visible: false, locked: true));
      await cubit.stream.firstWhere((s) => !s.busy);
      expect(
        cubit.state.plan!.segments.single.plan.graphics.map(
          (g) => g.graphic.id,
        ),
        [red.id],
      );
      expect(await pixel(), [255, 0, 0, 255]);
      await cubit.close();
      await art.dispose();
    },
  );
}
