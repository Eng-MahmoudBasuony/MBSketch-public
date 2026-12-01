import 'support/legacy_demo_project.dart';

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';
import 'package:mbsketch/features/layers/presentation/layer_panel/widgets/layer_header.dart';
import 'package:mbsketch/core/rendering/renderer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final font in [
      ('Inter', 'assets/fonts/Inter-Regular.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(font.$1)..addFont(rootBundle.load(font.$2))).load();
    }
  });
  testWidgets('layer cards preview, controls and touch/mouse reorder', (
    tester,
  ) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await tester.binding.setSurfaceSize(const Size(1360, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final boundaryKey = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundaryKey,
        child: const MBSketchApp(
          demoProjectBuilder: legacyDemoProject,
          showDemo: true,
        ),
      ),
    );
    await (() async {
      for (
        var i = 0;
        i < 80 && find.byType(LayerHeader).evaluate().isEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }
    })();
    await tester.pumpAndSettle();
    // Keep both drag endpoints inside the viewport of the taller tools panel.
    await tester.drag(
      find.byKey(const ValueKey('timeline-divider')),
      const Offset(0, 180),
    );
    await tester.pumpAndSettle();
    expect(find.byType(LayerHeader), findsNWidgets(2));
    expect(find.byTooltip('Save board snapshot (PNG, 4K+)'), findsOneWidget);
    expect(
      tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .where((w) => w.painter is LayerThumbnailPainter)
          .length,
      2,
    );
    ScenePainter painter() => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.painter)
        .whereType<ScenePainter>()
        .first;
    final original = painter().plan.project.scenes.first.graphics;
    await tester.tap(find.byTooltip('Lock layer').first);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Unlock layer'), findsOneWidget);
    await tester.tap(find.byTooltip('Hide layer').first);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Show layer'), findsOneWidget);
    await tester.tap(find.byTooltip('Show layer'));
    await tester.pumpAndSettle();
    final handles = find.descendant(
      of: find.byType(LayerHeader),
      matching: find.byType(ReorderableDragStartListener),
    );
    for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
      final before = painter().plan.project.scenes.first.graphics;
      final start = tester.getCenter(handles.last);
      // Drop within the upper half of the compact destination row. The old
      // fixed offset landed below its midpoint after the intentional redesign.
      final finish =
          tester.getCenter(handles.first) -
          Offset(0, tester.getSize(find.byType(LayerHeader).first).height / 4);
      final mouse = await tester.createGesture(kind: kind);
      await mouse.addPointer(location: start);
      await mouse.moveTo(start);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      if (kind == PointerDeviceKind.mouse) {
        expect(find.text('Drag to reorder layers'), findsOneWidget);
      }
      final gesture = mouse;
      await gesture.down(start);
      await tester.pump();
      await gesture.moveBy(const Offset(0, -30));
      await tester.pump(const Duration(milliseconds: 300));
      final proxy = find.byWidgetPredicate(
        (widget) => widget is TooltipVisibility && !widget.visible,
      );
      expect(proxy, findsOneWidget);
      expect(tester.takeException(), isNull);
      await gesture.moveTo(finish);
      await tester.pump(const Duration(milliseconds: 500));
      await gesture.up();
      await tester.pumpAndSettle();
      final reordered = painter().plan.project.scenes.first.graphics;
      expect(reordered.map((g) => g.id), before.reversed.map((g) => g.id));
      await gesture.removePointer();
      await tester.pumpAndSettle();
    }
    await tester.runAsync(() async {
      final image =
          await (boundaryKey.currentContext!.findRenderObject()
                  as RenderRepaintBoundary)
              .toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('artifacts/layers-ui.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
    final changed = painter().plan.project.scenes.first.graphics;
    expect(changed.map((g) => g.id), original.map((g) => g.id));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
