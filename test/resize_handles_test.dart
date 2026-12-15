import 'dart:math' as math;

import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/rendering/artwork.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/graphic_transform.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'handle gesture preserves unrelated graphics and one-step undo/redo',
    () async {
      final store = ArtworkStore();
      final graphic = Graphic(x: 30, y: 40, width: 120, height: 60);
      final other = Graphic(x: 300, locked: true);
      final editor = EditorCubit(
        store,
        project: DoodleProject(
          scenes: [
            Scene(graphics: [graphic, other]),
          ],
        ),
      );
      try {
        editor.select(graphic.id);
        editor.beginGesture();
        for (var i = 0; i < 20; i++) {
          editor.resizeSelectionFromHandle(
            ResizeHandle.left,
            const Offset(-1, 0),
          );
        }
        editor.endGesture();
        expect(editor.state.scene.graphics.first.width, 140);
        expect(editor.state.scene.graphics.last, same(other));
        editor.undo();
        expect(editor.state.scene.graphics.first.rect, graphic.rect);
        editor.redo();
        expect(editor.state.scene.graphics.first.width, 140);
        await editor.rebuild();
      } finally {
        await editor.close();
        store.dispose();
      }
    },
  );

  for (final angle in [0.0, math.pi / 2, -.7]) {
    for (final handle in ResizeHandle.values) {
      test('${handle.name} fixes opposite anchor at $angle', () {
        final original = Graphic(
          x: 100,
          y: 80,
          width: 120,
          height: 60,
          rotation: angle,
          svg: '<svg/>',
          duration: 3,
        );
        final opposite = ResizeHandle.values.firstWhere(
          (h) =>
              h.horizontal == -handle.horizontal &&
              h.vertical == -handle.vertical,
        );
        final resized = resizeGraphicFromHandle(
          original,
          handle,
          const Offset(12, 9),
        );
        expect(
          (opposite.point(resized) - opposite.point(original)).distance,
          lessThan(1e-9),
        );
        expect(hitResizeHandle(original, handle.point(original), 2), handle);
        expect(resized.id, original.id);
        expect(resized.svg, original.svg);
        expect(resized.duration, 3);
      });
    }
  }
  test('aspect ratio, minimum dimensions, locks and invalid input', () {
    final g = Graphic(width: 120, height: 60);
    final scaled = resizeGraphicFromHandle(
      g,
      ResizeHandle.left,
      const Offset(-30, 0),
      preserveAspect: true,
    );
    expect(scaled.width / scaled.height, 2);
    expect(
      resizeGraphicFromHandle(
        g,
        ResizeHandle.right,
        const Offset(-1000, 0),
      ).width,
      5,
    );
    final locked = g.copyWith(locked: true);
    expect(
      resizeGraphicFromHandle(locked, ResizeHandle.top, const Offset(0, 20)),
      same(locked),
    );
    expect(
      resizeGraphicFromHandle(g, ResizeHandle.top, const Offset(double.nan, 0)),
      same(g),
    );
  });
}
