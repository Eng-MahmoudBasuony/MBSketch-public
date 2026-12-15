import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/snapping.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const board = Size(960, 540);
  Graphic moving(double x) =>
      Graphic(id: 'moving', x: x, y: 100, width: 100, height: 100);
  test('gesture targets are reused and reset releases stale targets', () {
    final drag = SelectionDrag();
    Scene scene(double target) => Scene(
      graphics: [
        moving(200),
        Graphic(id: 'target', x: target, y: 300, width: 20, height: 20),
      ],
    );
    final first = drag.update(
      scene(205),
      {'moving'},
      board,
      Offset.zero,
      1,
      snapping: true,
    );
    expect(first.x, 205);
    final cached = drag.update(
      scene(208).copyWith(
        graphics: [
          moving(205),
          Graphic(id: 'target', x: 208, y: 300, width: 20, height: 20),
        ],
      ),
      {'moving'},
      board,
      Offset.zero,
      1,
      snapping: true,
    );
    expect(cached.x, 205);
    drag.reset();
    final next = drag.update(
      scene(203),
      {'moving'},
      board,
      Offset.zero,
      1,
      snapping: true,
    );
    expect(next.x, 203);
    drag.reset();
  });
  for (final zoom in [.2, 1.0, 4.0]) {
    test('slow and fast drags both escape a guide at zoom $zoom', () {
      var graphic = moving(0);
      final drag = SelectionDrag();
      for (var i = 1; i <= 20; i++) {
        final result = drag.update(
          Scene(graphics: [graphic]),
          {'moving'},
          board,
          Offset(1 / zoom, 0),
          zoom,
          snapping: true,
        );
        graphic = graphic.copyWith(
          x: graphic.x + result.delta.dx,
          y: graphic.y + result.delta.dy,
        );
        if (i < 8) expect(graphic.x, closeTo(0, 1e-9));
      }
      final fast = SelectionDrag().update(
        Scene(graphics: [moving(0)]),
        {'moving'},
        board,
        Offset(20 / zoom, 0),
        zoom,
        snapping: true,
      );
      expect(graphic.x, closeTo(20 / zoom, 1e-9));
      expect(graphic.x, closeTo(fast.delta.dx, 1e-9));
    });
  }
  test('Alt or toggle bypass catches up to the pointer and hides guides', () {
    final drag = SelectionDrag();
    final scene = Scene(graphics: [moving(0)]);
    expect(
      drag
          .update(
            scene,
            {'moving'},
            board,
            const Offset(3, 0),
            1,
            snapping: true,
          )
          .delta
          .dx,
      0,
    );
    final free = drag.update(
      scene,
      {'moving'},
      board,
      const Offset(1, 2),
      1,
      snapping: false,
    );
    expect(free.delta, const Offset(4, 2));
    expect(free.x, isNull);
    expect(free.y, isNull);
    expect(
      drag
          .update(
            scene,
            {'moving'},
            board,
            const Offset(.125, -.25),
            1,
            snapping: false,
          )
          .delta,
      const Offset(.125, -.25),
    );
    drag.update(
      scene,
      {'moving'},
      board,
      const Offset(3, 0),
      1,
      snapping: true,
    );
    drag.reset();
    expect(
      drag
          .update(
            scene,
            {'moving'},
            board,
            const Offset(1, 0),
            1,
            snapping: false,
          )
          .delta
          .dx,
      1,
    );
  });
  test('reversing direction releases the snap without losing small deltas', () {
    final drag = SelectionDrag();
    var g = moving(0);
    for (final dx in [5.0, -1.0, -1.0, -1.0, -1.0, -1.0, -3.0, -3.0, -3.0]) {
      final r = drag.update(
        Scene(graphics: [g]),
        {'moving'},
        board,
        Offset(dx, 0),
        1,
        snapping: true,
      );
      g = g.copyWith(x: g.x + r.delta.dx);
    }
    expect(g.x, -9);
  });
  test(
    'rotated group drag preserves spacing, locked items and one-step undo',
    () async {
      final store = ArtworkStore();
      final original = DoodleProject(
        scenes: [
          Scene(
            graphics: [
              moving(0).copyWith(rotation: math.pi / 2),
              moving(140).copyWith(id: 'second'),
              moving(300).copyWith(id: 'locked', locked: true),
            ],
          ),
        ],
      );
      final cubit = EditorCubit(store, project: original);
      addTearDown(() async {
        await cubit.close();
        store.dispose();
      });
      cubit.select('moving');
      cubit.select('second', additive: true);
      cubit.select('locked', additive: true);
      final drag = SelectionDrag();
      cubit.beginGesture();
      for (var i = 0; i < 20; i++) {
        final state = cubit.state;
        final r = drag.update(
          state.scene,
          state.selection,
          board,
          const Offset(1, 0),
          1,
          snapping: true,
        );
        cubit.moveSelection(r.delta, history: false);
      }
      cubit.endGesture();
      final graphics = cubit.state.scene.graphics;
      expect(graphics[0].x, closeTo(20, 1e-9));
      expect(graphics[1].x - graphics[0].x, 140);
      expect(graphics[0].rotation, math.pi / 2);
      expect(graphics[2].x, 300);
      cubit.undo();
      expect(cubit.state.project.toJson(), original.toJson());
      expect(cubit.canUndo, isFalse);
    },
  );
}
