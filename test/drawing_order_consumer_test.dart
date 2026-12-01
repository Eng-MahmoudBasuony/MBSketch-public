import 'support/async_test_driver.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/drawing_order/presentation/order_editor/drawing_order_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/drawing/presentation/drawing_canvas/drawing_surface.dart';
import 'package:mbsketch/features/drawing_order/presentation/order_editor/widgets/drawing_order_overlay.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/widgets/native_app_menu.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/widgets/application_header.dart';

import 'library_sidebar_workflow_test.dart';
import 'preview_start_widget_test.dart' show DelayedPausePlatform;

import 'package:audioplayers_platform_interface/audioplayers_platform_interface.dart';

Iterable<PlatformMenuItem> drawingOrderNativeItems(
  List<PlatformMenuItem> items,
) sync* {
  for (final item in items) {
    yield item;
    if (item is PlatformMenu) {
      yield* drawingOrderNativeItems(item.menus);
    }
    if (item is PlatformMenuItemGroup) {
      yield* drawingOrderNativeItems(item.members);
    }
  }
}

void mockDrawingOrderNativeMenu(WidgetTester tester) {
  debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
  addTearDown(() => debugDefaultTargetPlatformOverride = null);
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('flutter/menu'),
    (_) async => null,
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter/menu'),
      null,
    ),
  );
}

PlatformMenuItem drawingOrderNativeCommand(WidgetTester tester, String label) =>
    drawingOrderNativeItems(
      tester.widget<PlatformMenuBar>(find.byType(PlatformMenuBar)).menus,
    ).firstWhere((item) => item.label == label);

void main() {
  setUpAll(LibrarySidebarFixture.fonts);
  testWidgets(
    'overlapping canvas ordering skips chosen units while normal selection stays topmost',
    (tester) async {
      final f = await LibrarySidebarFixture.open(tester);
      final graphics = [
        Graphic(
          id: 'label',
          svg: librarySidebarSvg,
          x: 80,
          y: 80,
          width: 100,
          height: 60,
        ),
        Graphic(
          id: 'arrow',
          svg: librarySidebarSvg,
          x: 60,
          y: 60,
          width: 140,
          height: 100,
        ),
      ];
      f.editor.load(
        DoodleProject(
          scenes: [Scene(id: 'overlap', graphics: graphics)],
        ),
      );
      await f.until(() => !f.editor.state.busy);
      await f.settle();
      Future<void> hit() async {
        final surface = find.byType(DrawingSurface);
        final fit = tester.widget<DrawingSurface>(surface).fit;
        final box = tester.renderObject<RenderBox>(surface);
        await tester.tapAt(box.localToGlobal(const Offset(120, 110) * fit));
        await f.settle();
      }

      await hit();
      expect(f.editor.state.selection, {'arrow'});
      final project = f.editor.state.project, plan = f.editor.state.plan;
      f.window.beginDrawingOrder(DrawingOrderScope.scene);
      await f.settle();
      await hit();
      expect(f.window.drawingOrder.state.choices, ['arrow']);
      await hit();
      expect(f.window.drawingOrder.state.choices, ['arrow', 'label']);
      expect(f.window.drawingOrder.state.remainingCount, 0);
      expect(f.editor.state.project, same(project));
      expect(f.editor.state.plan, same(plan));
      f.window.cancelDrawingOrder();
      await f.settle();
      await hit();
      expect(f.editor.state.selection, {'arrow'});
      expect(f.editor.state.project, same(project));
    },
  );
  testWidgets(
    'header Undo follows ordering draft without consuming document history',
    (tester) async {
      final f = await LibrarySidebarFixture.open(tester);
      final first = f.editor.state.scene.graphics.first;
      f.editor.updateGraphic(first.copyWith(x: first.x + 1));
      await f.settle();
      final document = f.editor.state.project;
      Finder undo() => find.descendant(
        of: find.byType(ApplicationHeader),
        matching: find.widgetWithText(TextButton, 'Undo'),
      );
      VoidCallback? callback() => tester.widget<TextButton>(undo()).onPressed;
      expect(callback(), isNotNull);
      f.window.beginDrawingOrder(DrawingOrderScope.scene);
      await f.settle();
      expect(callback(), isNull);
      f.window.drawingOrder.choose(f.editor.state.scene.graphics.last.id);
      await f.settle();
      expect(callback(), isNotNull);
      await tester.tap(undo());
      await f.settle();
      expect(f.window.drawingOrder.state.choices, isEmpty);
      expect(f.editor.state.project, same(document));
      expect(f.editor.canUndo, isTrue);
      expect(callback(), isNull);
      f.window.cancelDrawingOrder();
      await f.settle();
      expect(callback(), isNotNull);
      await tester.tap(undo());
      await f.settle();
      expect(f.editor.state.scene.graphics.first.x, first.x);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'native Undo follows draft choices and keeps document history and cached canvas intact',
    (tester) async {
      mockDrawingOrderNativeMenu(tester);
      final f = await LibrarySidebarFixture.open(tester);
      final first = f.editor.state.scene.graphics.first;
      f.editor.updateGraphic(first.copyWith(x: first.x + 1));
      await f.settle();
      final document = f.editor.state.project;
      expect(f.editor.canUndo, true);
      expect(drawingOrderNativeCommand(tester, 'Undo').onSelected, isNotNull);
      f.window.beginDrawingOrder(DrawingOrderScope.scene);
      await f.settle();
      expect(drawingOrderNativeCommand(tester, 'Undo').onSelected, isNull);
      expect(drawingOrderNativeCommand(tester, 'Redo').onSelected, isNull);
      final cachedCanvas = tester
          .widget<NativeAppMenu>(find.byType(NativeAppMenu))
          .child;
      final focus = FocusManager.instance.primaryFocus;
      f.window.drawingOrder.choose(f.editor.state.scene.graphics.last.id);
      await f.settle();
      expect(
        tester.widget<NativeAppMenu>(find.byType(NativeAppMenu)).child,
        same(cachedCanvas),
      );
      expect(FocusManager.instance.primaryFocus, same(focus));
      final undo = drawingOrderNativeCommand(tester, 'Undo');
      final shortcut = undo.shortcut as SingleActivator;
      expect(shortcut.trigger, LogicalKeyboardKey.keyZ);
      expect(shortcut.meta, true);
      expect(shortcut.control, false);
      expect(undo.onSelected, isNotNull);
      undo.onSelected!();
      await f.settle();
      expect(f.window.drawingOrder.state.choices, isEmpty);
      expect(f.editor.state.project, same(document));
      expect(f.editor.canUndo, true);
      expect(drawingOrderNativeCommand(tester, 'Undo').onSelected, isNull);
      f.window.drawingOrder.choose(first.id);
      await f.settle();
      expect(drawingOrderNativeCommand(tester, 'Undo').onSelected, isNotNull);
      f.window.editDrawingOrder(f.window.drawingOrder.reset);
      await f.settle();
      expect(drawingOrderNativeCommand(tester, 'Undo').onSelected, isNull);
      f.window.drawingOrder.choose(first.id);
      await f.settle();
      f.editor.reorderGraphic(0, f.editor.state.scene.graphics.length - 1);
      await f.settle();
      expect(f.window.drawingOrder.state.stale, true);
      expect(drawingOrderNativeCommand(tester, 'Undo').onSelected, isNotNull);
      drawingOrderNativeCommand(tester, 'Undo').onSelected!();
      await f.settle();
      expect(f.editor.state.project, same(document));
      debugDefaultTargetPlatformOverride = null;
    },
  );

  testWidgets(
    'native draft Undo stops preview and respects focused text Actions',
    (tester) async {
      mockDrawingOrderNativeMenu(tester);
      final f = await LibrarySidebarFixture.open(tester);
      final document = f.editor.state.project;
      f.window.beginDrawingOrder(DrawingOrderScope.scene);
      f.window.drawingOrder.choose(f.editor.state.scene.graphics.last.id);
      await f.settle();
      await tester.tap(f.search);
      await tester.enterText(
        find.descendant(of: f.search, matching: find.byType(EditableText)),
        'draft search',
      );
      await f.settle();
      final textFocus = FocusManager.instance.primaryFocus;
      drawingOrderNativeCommand(tester, 'Undo').onSelected!();
      await f.settle();
      expect(f.window.drawingOrder.state.choices.length, 1);
      expect(FocusManager.instance.primaryFocus, same(textFocus));
      expect(f.editor.state.project, same(document));
      textFocus?.unfocus();
      await f.settle();
      await pumpPendingOperation(
        tester,
        f.window.previewDrawingOrder() as Future<void>,
      );
      await f.settle();
      expect(f.window.preview, true);
      expect(drawingOrderNativeCommand(tester, 'Undo').onSelected, isNotNull);
      drawingOrderNativeCommand(tester, 'Undo').onSelected!();
      await f.settle();
      expect(f.window.preview, false);
      expect(f.window.drawingOrder.state.choices, isEmpty);
      expect(f.editor.state.project, same(document));
      expect(f.editor.canUndo, false);
      debugDefaultTargetPlatformOverride = null;
    },
  );

  for (final locale in ['en', 'ar']) {
    testWidgets(
      'real canvas draft click/group/apply/undo/cancel/resize $locale',
      (tester) async {
        final f = await LibrarySidebarFixture.open(tester, locale: locale);
        final graphics = [
          for (var i = 0; i < 4; i++)
            Graphic(
              id: 'g$i',
              name: 'Element $i عنصر',
              svg: librarySidebarSvg,
              x: 60 + i * 180,
              y: 80,
              width: 100,
              height: 60,
              groupId: i == 1 || i == 3 ? 'pair' : null,
              locked: i == 3,
            ),
        ];
        f.editor.load(
          DoodleProject(
            scenes: [
              Scene(id: 'scene', graphics: graphics),
              Scene(id: 'other'),
            ],
          ),
        );
        await f.until(() => !f.editor.state.busy);
        await f.settle();
        final project = f.editor.state.project,
            originalPlan = f.editor.state.plan;
        await tester.tap(
          find.byTooltip(locale == 'en' ? 'Drawing order' : 'ترتيب الرسم'),
        );
        await f.settle();
        await tester.tap(
          find.text(
            locale == 'en' ? 'Order whole scene' : 'ترتيب المشهد كاملًا',
          ),
        );
        await f.settle();
        expect(f.window.drawingOrder.state.active, true);
        expect(find.byType(DrawingOrderOverlay), findsOneWidget);
        Future<void> hit(int index) async {
          final surface = find.byType(DrawingSurface);
          final fit = tester.widget<DrawingSurface>(surface).fit;
          final box = tester.renderObject<RenderBox>(surface);
          await tester.tapAt(
            box.localToGlobal(Offset(100 + index * 180, 110) * fit),
          );
          await f.settle();
        }

        await hit(3);
        expect(f.window.drawingOrder.state.resultIds, ['g1', 'g3', 'g0', 'g2']);
        await hit(1);
        expect(f.window.drawingOrder.state.choices.length, 1);
        expect(f.editor.state.project, same(project));
        expect(f.editor.state.plan, same(originalPlan));
        expect(f.editor.canUndo, false);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await f.settle();
        expect(f.editor.state.project, same(project));
        tester.view.physicalSize = const Size(560, 900);
        await f.settle();
        expect(tester.takeException(), isNull);
        expect(f.window.drawingOrder.state.resultIds, ['g1', 'g3', 'g0', 'g2']);
        tester.view.physicalSize = const Size(1360, 900);
        await f.settle();
        await tester.tap(find.text(locale == 'en' ? 'Apply' : 'تطبيق'));
        await f.settle();
        await f.until(() => !f.editor.state.busy);
        expect(f.editor.state.scene.graphics.map((g) => g.id), [
          'g1',
          'g3',
          'g0',
          'g2',
        ]);
        expect(f.window.drawingOrder.state.active, false);
        expect(find.byType(DrawingOrderOverlay), findsNothing);
        f.editor.undo();
        await f.settle();
        expect(f.editor.state.scene.graphics.map((g) => g.id), [
          'g0',
          'g1',
          'g2',
          'g3',
        ]);
        expect(f.editor.canUndo, false);
        f.editor.redo();
        await f.settle();
        f.editor.select('g0');
        await f.settle();
        f.window.beginDrawingOrder(DrawingOrderScope.selection);
        await f.settle();
        await hit(0);
        f.window.cancelDrawingOrder();
        await f.settle();
        expect(f.editor.state.scene.graphics.map((g) => g.id), [
          'g1',
          'g3',
          'g0',
          'g2',
        ]);
        f.window.beginDrawingOrder(DrawingOrderScope.scene);
        await f.settle();
        f.editor.selectScene(1);
        await f.settle();
        expect(f.window.drawingOrder.state.stale, true);
      },
    );
  }
  for (final action in ['cancel', 'reset', 'noopApply', 'edit', 'close']) {
    testWidgets(
      'temporary preview rejects $action during delayed audio pause',
      (tester) async {
        final f = await LibrarySidebarFixture.open(tester);
        final platform =
            AudioplayersPlatformInterface.instance as DelayedPausePlatform;
        f.window.beginDrawingOrder(DrawingOrderScope.scene);
        await f.settle();
        f.window.audio.musicPlayer;
        f.window.audio.voicePlayer;
        await f.settle();
        platform.gate = Completer<void>();
        final pauses = platform.pauses;
        final future = f.window.previewDrawingOrder() as Future<void>;
        await f.until(() => platform.pauses > pauses);
        switch (action) {
          case 'cancel':
            f.window.cancelDrawingOrder();
          case 'reset':
            f.window.editDrawingOrder(f.window.drawingOrder.reset);
          case 'noopApply':
            f.window.applyDrawingOrder();
          case 'edit':
            f.editor.updateGraphic(
              f.editor.state.scene.graphics.first.copyWith(x: 99),
            );
          case 'close':
            await tester.pumpWidget(const SizedBox());
        }
        platform.gate!.complete();
        platform.gate = null;
        await pumpPendingOperation(tester, future);
        await f.settle();
        if (action != 'close') expect(f.window.preview, false);
      },
    );
  }
  for (final action in ['reset', 'undo', 'keyboardUndo']) {
    testWidgets(
      'running draft preview stops on real $action without committing',
      (tester) async {
        final f = await LibrarySidebarFixture.open(tester);
        final project = f.editor.state.project;
        f.window.beginDrawingOrder(DrawingOrderScope.scene);
        f.window.drawingOrder.choose(f.editor.state.scene.graphics.last.id);
        await f.settle();
        await pumpPendingOperation(
          tester,
          f.window.previewDrawingOrder() as Future<void>,
        );
        await f.settle();
        expect(f.window.preview, true);
        if (action == 'keyboardUndo') {
          await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
        } else {
          await tester.tap(
            find.text(action == 'reset' ? 'Restart order' : 'Undo last choice'),
          );
        }
        await f.settle();
        expect(f.window.preview, false);
        expect(f.window.drawingOrder.state.choices, isEmpty);
        expect(f.editor.state.project, same(project));
        expect(f.editor.canUndo, false);
      },
    );
  }
}
