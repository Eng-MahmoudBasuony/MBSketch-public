import 'package:mbsketch/features/timeline_view/presentation/timeline/timeline_panel.dart';

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/features/image_elements/application/image_import.dart';
import 'package:mbsketch/features/timeline_view/presentation/timeline/widgets/timeline_strip.dart';
import 'package:mbsketch/features/layers/presentation/layer_panel/widgets/layer_header.dart';
import 'package:mbsketch/features/layers/presentation/layer_panel/widgets/revealable_layer_list.dart';
import 'package:mbsketch/features/drawing/presentation/drawing_canvas/drawing_surface.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/editor_app.dart';
import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';
import 'package:mbsketch/features/layers/presentation/layer_panel/layer_panel_cubit.dart';
import 'package:mbsketch/features/layers/presentation/layer_panel/widgets/layer_timing_fields.dart';

import 'image_elements_test.dart' show docsPng;

import 'dart:ui' as ui;

void main() {
  testWidgets(
    'Image-only and annotated scenes preview directly without timing setup',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1360, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final project = await tester.runAsync(() async {
        final art = ArtworkStore();
        try {
          final image = await ImageImport(art)
              .create('Docs.png', await docsPng(), const Size(960, 540));
          return DoodleProject(
            title: 'Docs lesson',
            scenes: [
              Scene(graphics: [image.copyWith(locked: true)]),
            ],
          );
        } finally {
          await art.dispose();
        }
      });
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({
            'opendoodler.recent': jsonEncode([project!.toJson()]),
          });
      for (final font in [
        ('Inter', 'assets/fonts/Inter-Regular.ttf'),
        ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
      ]) {
        await (FontLoader(font.$1)..addFont(rootBundle.load(font.$2))).load();
      }
      final boundary = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(key: boundary, child: const MBSketchApp()),
      );
      Future<void> settle() async {
        await (() async {
          for (var i = 0; i < 20; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 30)),
            );
            await tester.pump();
          }
        })();
        await tester.pumpAndSettle();
      }

      Future<void> previewAndStop() async {
        await tester.tap(find.text('Preview'));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        final active = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((w) => w.painter)
            .whereType<ScenePainter>()
            .first;
        expect(active.editorScene, isNull);
        expect(active.time, greaterThan(0));
        expect(
          active.plan.segments.single.plan.graphics.first.artwork.isRaster,
          isTrue,
        );
        await tester.tap(find.byTooltip('Stop Preview'));
        await settle();
      }

      await settle();
      await tester.tap(find.text('Docs lesson'));
      await settle();
      expect(find.text('Import PNG / JPEG'), findsOneWidget);
      expect(find.byType(TimelineStrip), findsOneWidget);
      expect(find.text('Image and annotation timing'), findsNothing);
      expect(find.byType(LayerHeader), findsOneWidget);
      expect(find.text('Visible duration (s)'), findsNothing);
      final timeline = find.ancestor(
        of: find.byType(TimelineStrip),
        matching: find.byType(TimelinePanel),
      );
      expect(timeline, findsOneWidget);
      await previewAndStop();
      // Expand the layer workspace through the same user-facing divider.
      await tester.drag(
        find.byKey(const ValueKey('timeline-divider')),
        const Offset(0, 140),
      );
      await settle();
      await tester.tap(find.byTooltip('Draw line'));
      await tester.pumpAndSettle();
      final surface = find.byType(DrawingSurface);
      final center = tester.getCenter(surface);
      final gesture = await tester.startGesture(
        center - const Offset(30, 0),
        kind: PointerDeviceKind.mouse,
      );
      await gesture.moveTo(center + const Offset(40, 0));
      await gesture.up();
      await settle();
      final painter = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((w) => w.painter)
          .whereType<ScenePainter>()
          .first;
      final graphics = painter.plan.project.scenes.single.graphics;
      expect(graphics.length, 2);
      // Both rows remain available in the adaptive, lazily built layer panel.
      // Validate each row through its actual scroll path rather than requiring
      // both controls to be instantiated outside the viewport.
      final layerScroll = find
          .descendant(
            of: find.byType(RevealableLayerList),
            matching: find.byType(Scrollable),
          )
          .first;
      for (final graphic in graphics.reversed) {
        final row = find.descendant(
          of: find.byType(RevealableLayerList),
          matching: find.byWidgetPredicate(
            (w) => w is Card && w.key == ValueKey(graphic.id),
          ),
        );
        await tester.scrollUntilVisible(row, 100, scrollable: layerScroll);
        await settle();
        expect(
          find.descendant(of: row, matching: find.byType(LayerHeader)),
          findsOneWidget,
        );
        // Header centers may be occupied by accessible lock/visibility
        // targets. Select through the actual layer label, as a user would.
        final label = find.descendant(
          of: row,
          matching: find.text(graphic.name),
        );
        expect(label, findsOneWidget);
        await tester.ensureVisible(label);
        await tester.tap(label);
        await settle();
        final dynamic window = tester.state(find.byType(EditorWindow));
        expect(window.editor.state.selection, {graphic.id});
        final Graphic selected = window.editor.state.scene.graphics.singleWhere(
          (Graphic current) => current.id == graphic.id,
        );
        expect(selected.locked, graphic.locked);
        expect(selected.visible, graphic.visible);
        final tabs = find.byType(SegmentedButton<LayerInspectorTab>);
        await tester.tap(
          find.descendant(of: tabs, matching: find.text('Timing')),
        );
        await settle();
        expect(find.byType(LayerTimingFields), findsOneWidget);
        final timing = tester.widget<LayerTimingFields>(
          find.byType(LayerTimingFields),
        );
        expect(timing.duration, graphic.duration);
        expect(timing.delay, graphic.delay);
      }
      expect(find.text('Start in scene (s)'), findsNothing);
      expect(find.text('Visible duration (s)'), findsNothing);
      expect(find.byType(TimelineStrip), findsOneWidget);
      expect(timeline, findsOneWidget);
      expect(graphics.first.rect, project.scenes.single.graphics.first.rect);
      expect(graphics.first.locked, true);
      expect(graphics.last.svg, isNotNull);
      expect(find.text('Sequence drawing timing'), findsNothing);
      expect(find.text('Independent timing'), findsNothing);
      await previewAndStop();
      expect(tester.takeException(), isNull);
      if (Platform.environment['IMAGE_ELEMENT_EVIDENCE'] == '1') {
        await tester.runAsync(() async {
          final shot =
              await (boundary.currentContext!.findRenderObject()
                      as RenderRepaintBoundary)
                  .toImage();
          await Directory('artifacts/image-elements').create(recursive: true);
          await File('artifacts/image-elements/editor.png').writeAsBytes(
            (await shot.toByteData(format: ui.ImageByteFormat.png))!.buffer
                .asUint8List(),
          );
          shot.dispose();
        });
      }
      await tester.pumpWidget(const SizedBox());
      await settle();
    },
  );
}
