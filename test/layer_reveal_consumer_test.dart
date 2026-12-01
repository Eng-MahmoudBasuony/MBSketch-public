import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart' show kSecondaryMouseButton;
import 'package:flutter/services.dart';

import 'dart:ui' show PointerDeviceKind;

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/drawing/presentation/drawing_canvas/drawing_surface.dart';
import 'package:mbsketch/features/layers/presentation/layer_panel/widgets/layer_header.dart';
import 'package:mbsketch/features/layers/presentation/layer_panel/widgets/revealable_layer_list.dart';

import 'library_sidebar_workflow_test.dart';

void main() {
  setUpAll(LibrarySidebarFixture.fonts);
  for (final locale in ['en', 'ar']) {
    testWidgets(
      'real canvas click reveals bottom group member, edits/history stay separate $locale',
      (tester) async {
        final f = await LibrarySidebarFixture.open(tester, locale: locale);
        f.editor.load(
          DoodleProject(
            title: 'Temporary layer QA',
            scenes: [
              Scene(
                id: 'scene',
                graphics: [
                  for (var i = 0; i < 120; i++)
                    Graphic(
                      id: 'g$i',
                      name: 'Layer $i عنصر',
                      svg: librarySidebarSvg,
                      x: i == 0 ? 40 : 700,
                      y: i == 0 ? 40 : 300,
                      width: 80,
                      height: 40,
                      groupId: i < 2 ? 'pair' : null,
                    ),
                ],
              ),
              Scene(id: 'other'),
            ],
          ),
        );
        await f.until(() => !f.editor.state.busy);
        await f.settle();
        final surface = find.byType(DrawingSurface);
        final fit = tester.widget<DrawingSurface>(surface).fit;
        final box = tester.renderObject<RenderBox>(surface);
        final canvasFocus = FocusManager.instance.primaryFocus;
        await tester.tapAt(box.localToGlobal(const Offset(70, 60) * fit));
        await f.settle();
        for (var i = 0; i < 70; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        await f.settle();
        await f.settle();
        expect(f.editor.state.selection, {'g0', 'g1'});
        expect(f.window.layerReveal.target.graphicId, 'g0');
        final header = find.byWidgetPredicate(
          (w) => w is LayerHeader && w.graphic.id == 'g0',
        );
        expect(header, findsOneWidget);
        final listRect = tester.getRect(find.byType(ReorderableListView));
        final rect = tester.getRect(header);
        expect(rect.top, greaterThanOrEqualTo(listRect.top - 1));
        expect(rect.bottom, lessThanOrEqualTo(listRect.bottom + 1));
        expect(f.editor.canUndo, isFalse);
        expect(FocusManager.instance.primaryFocus, same(canvasFocus));
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await f.settle();
        expect(f.editor.state.scene.graphics.first.x, 41);
        expect(f.editor.state.scene.graphics[1].x, 701);
        f.editor.undo();
        await f.settle();
        expect(f.editor.state.scene.graphics.first.x, 40);
        await tester.tapAt(box.localToGlobal(const Offset(70, 60) * fit));
        await f.settle();
        await f.settle();
        // Additive canvas selection targets the last actual hit, not group order.
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.tapAt(box.localToGlobal(const Offset(740, 320) * fit));
        await f.settle();
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await f.settle();
        await f.settle();
        expect(f.editor.state.selection, {'g0', 'g1', 'g119'});
        expect(f.window.layerReveal.target.graphicId, 'g119');

        final focus = FocusManager.instance.primaryFocus;
        final scroll = tester
            .widget<ReorderableListView>(find.byType(ReorderableListView))
            .scrollController!;
        final offset = scroll.offset;
        f.editor.updateGraphic(
          f.editor.state.scene.graphics.first.copyWith(delay: 2),
        );
        await f.settle();
        expect(scroll.offset, offset);
        expect(FocusManager.instance.primaryFocus, same(focus));
        f.editor.undo();
        await f.settle();
        expect(f.editor.state.scene.graphics.first.delay, 0);
        f.editor.redo();
        await f.settle();
        expect(f.editor.state.scene.graphics.first.delay, 2);
        f.window.selectAllWithoutReveal();
        await f.settle();
        expect(f.window.layerReveal.target, isNull);
        final allOffset = scroll.offset;
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await f.settle();
        expect(scroll.offset, allOffset);
        f.editor.selectScene(1);
        await f.settle();
        expect(f.window.layerReveal.target, isNull);
        expect(find.byType(RevealableLayerList), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'real drag defers reveal; closed tools retain target and explicit action opens them',
    (tester) async {
      final f = await LibrarySidebarFixture.open(tester);
      f.editor.load(
        DoodleProject(
          scenes: [
            Scene(
              id: 'drag-scene',
              graphics: [
                for (var i = 0; i < 60; i++)
                  Graphic(
                    id: 'd$i',
                    name: 'Drag $i',
                    svg: librarySidebarSvg,
                    x: i == 0 ? 40 : 700,
                    y: i == 0 ? 40 : 300,
                    width: 80,
                    height: 40,
                  ),
              ],
            ),
          ],
        ),
      );
      await f.until(() => !f.editor.state.busy);
      await f.settle();
      final surface = find.byType(DrawingSurface);
      final fit = tester.widget<DrawingSurface>(surface).fit;
      final box = tester.renderObject<RenderBox>(surface);
      final scroll = tester
          .widget<ReorderableListView>(find.byType(ReorderableListView))
          .scrollController!;
      final drag = await tester.startGesture(
        box.localToGlobal(const Offset(70, 60) * fit),
        kind: PointerDeviceKind.mouse,
      );
      await drag.moveBy(const Offset(30, 12));
      await f.settle();
      expect(f.window.layerReveal.gestureActive, isTrue);
      expect(f.window.layerReveal.target.graphicId, 'd0');
      expect(scroll.offset, 0);
      await drag.moveBy(const Offset(10, 2));
      await f.settle();
      expect(scroll.offset, 0);
      await drag.up();
      await f.settle();
      await f.settle();
      expect(f.window.layerReveal.gestureActive, isFalse);
      expect(scroll.offset, greaterThan(0));
      expect(f.editor.canUndo, isTrue);
      f.editor.undo();
      await f.settle();
      expect(f.editor.canUndo, isFalse);
      expect(f.editor.state.scene.graphics.first.x, 40);
      scroll.jumpTo(0);
      await f.settle();
      final handle = find.byType(ReorderableDragStartListener).first;
      final reorder = await tester.startGesture(
        tester.getCenter(handle),
        kind: PointerDeviceKind.mouse,
      );
      await reorder.moveBy(const Offset(0, 20));
      await f.settle();
      f.window.selectOnBoard('d0');
      await f.settle();
      expect(
        find.byWidgetPredicate((w) => w is LayerHeader && w.graphic.id == 'd0'),
        findsNothing,
      );
      await reorder.up();
      await f.settle();
      await f.settle();
      expect(
        find.byWidgetPredicate((w) => w is LayerHeader && w.graphic.id == 'd0'),
        findsOneWidget,
      );
      expect(f.editor.state.scene.graphics.map((g) => g.id).toSet().length, 60);
      f.window.setState(() => f.window.showActions = false);
      await f.settle();
      await tester.tapAt(box.localToGlobal(const Offset(70, 60) * fit));
      await f.settle();
      // Hiding tools reflows the board; use the current fit/transform for hit.
      final newFit = tester.widget<DrawingSurface>(surface).fit;
      final newBox = tester.renderObject<RenderBox>(surface);
      await tester.tapAt(newBox.localToGlobal(const Offset(70, 60) * newFit));
      await f.settle();
      expect(f.window.showActions, isFalse);
      expect(f.window.layerReveal.target.graphicId, 'd0');
      final menuPoint = newBox.localToGlobal(const Offset(70, 60) * newFit);
      final click = await tester.startGesture(
        menuPoint,
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await click.up();
      await f.settle();
      await tester.tap(find.text('Show in layers'));
      await f.settle();
      await f.settle();
      expect(f.window.showActions, isTrue);
      final header = find.byWidgetPredicate(
        (w) => w is LayerHeader && w.graphic.id == 'd0',
      );
      expect(header, findsOneWidget);
      final rect = tester.getRect(header),
          viewport = tester.getRect(find.byType(ReorderableListView));
      expect(rect.top, greaterThanOrEqualTo(viewport.top - 1));
      expect(rect.bottom, lessThanOrEqualTo(viewport.bottom + 1));
      expect(tester.takeException(), isNull);
    },
  );
}
