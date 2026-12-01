import 'package:mbsketch/features/timeline_view/presentation/timeline/timeline_view_cubit.dart';

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/application/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/graphic_transform.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/features/timeline_view/presentation/timeline/widgets/timeline_strip.dart';
import 'package:mbsketch/features/drawing/application/drawing_cubit.dart';
import 'package:mbsketch/features/drawing/domain/drawing_stroke.dart';
import 'package:mbsketch/features/drawing/presentation/drawing_canvas/drawing_surface.dart';
import 'package:mbsketch/features/drawing/presentation/drawing_canvas/widgets/drawing_toolbar.dart';
import 'package:mbsketch/features/camera_workspace/presentation/camera_editor/widgets/camera_canvas.dart';
import 'package:mbsketch/features/camera_workspace/presentation/camera_editor/camera_panel.dart';
import 'package:mbsketch/features/design_system/presentation/fields/numeric_field.dart';
import 'package:mbsketch/features/focus/domain/focus_effect.dart';
import 'package:mbsketch/l10n/app_strings.dart';
import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'move-only survives style, picker and cancellation without pointer drafts',
    () async {
      final c = DrawingCubit()..choose(DrawingTool.select, moveOnly: true);
      c.configure(const DrawingStyle(color: 0xff8647c9, width: 8));
      c.setPickerOpen(true);
      c.setPickerOpen(false);
      c.cancel();
      expect(c.state.moveOnly, true);
      expect(c.state.enabled, false);
      c.begin(const Offset(1, 2), 'scene');
      expect(c.state.points, isEmpty);
      c.choose(DrawingTool.arrow);
      expect(c.state.moveOnly, false);
      expect(c.state.style.width, 8);
      c.choose(DrawingTool.select);
      expect(c.state.moveOnly, false);
      await c.close();
    },
  );
  test(
    'overlapping targets choose exact handle; move-only bypasses all handles',
    () {
      for (final angle in [0.0, .7, -1.2]) {
        final g = Graphic(width: 10, height: 5, rotation: angle);
        for (final handle in ResizeHandle.values) {
          expect(hitResizeHandle(g, handle.point(g), 12), handle);
          expect(
            hitResizeHandle(g, handle.point(g), 12, moveOnly: true),
            isNull,
          );
        }
        expect(hitResizeHandle(g, g.rect.center, double.nan), isNull);
      }
    },
  );
  setUpAll(() async {
    for (final font in [
      ('Inter', 'assets/fonts/Inter-Regular.ttf'),
      ('Tajawal', 'assets/fonts/Tajawal-Regular.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(font.$1)..addFont(rootBundle.load(font.$2))).load();
    }
  });
  for (final config in [
    (locale: 'en', width: 1360.0, dark: false),
    (locale: 'ar', width: 1360.0, dark: true),
    (locale: 'en', width: 800.0, dark: true),
    (locale: 'ar', width: 800.0, dark: false),
  ]) {
    testWidgets(
      'thin selected artwork moves/deletes with undo ${config.locale} ${config.width}',
      (tester) async {
        // Asset futures must belong to this test's async zone on each full launch.
        rootBundle.clear();
        final previous = SharedPreferencesAsyncPlatform.instance;
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox());
          SharedPreferencesAsyncPlatform.instance = previous;
        });
        tester.view.physicalSize = Size(config.width, 900);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.platformBrightnessTestValue = config.dark
            ? Brightness.dark
            : Brightness.light;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        final original = Graphic(
          name: 'Thin green annotation',
          x: 400,
          y: 300,
          width: 130,
          height: 28,
          rotation: .3,
          duration: 3,
          svg: '<svg xmlns="http://www.w3.org/2000/svg" width="130" height="28" data-mbsketch-reveal="centerline"><path d="M2 20 Q40 2 64 18 T128 9" stroke="#2e7d32" stroke-width="6" fill="none"/></svg>',
        );
        final locked = Graphic(
          name: 'Locked artwork',
          x: 20,
          y: 30,
          width: 100,
          height: 60,
          locked: true,
          svg: '<svg xmlns="http://www.w3.org/2000/svg" width="100" height="60"><rect width="100" height="60" fill="white"/></svg>',
        );
        final other = Graphic(
          name: 'Frame',
          x: 180,
          y: 180,
          width: 70,
          height: 45,
          svg: '<svg xmlns="http://www.w3.org/2000/svg" width="70" height="45"><rect x="2" y="2" width="66" height="41" fill="none" stroke="black" stroke-width="2"/></svg>',
        );
        final project = DoodleProject(
          title: 'Move regression',
          scenes: [
            Scene(graphics: [locked, other, original]),
          ],
        );
        SharedPreferencesAsyncPlatform.instance =
            InMemorySharedPreferencesAsync.withData({
              'opendoodler.recent': jsonEncode([project.toJson()]),
              'mbsketch.language': config.locale,
            });
        final snapshot = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(key: snapshot, child: const MBSketchApp()),
        );
        Future<void> settle() async {
          await (() async {
            for (var i = 0; i < 10; i++) {
              await tester.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 30)),
              );
              await tester.pump();
            }
          })();
          await tester.pumpAndSettle();
        }

        String tr(String s) =>
            config.locale == 'ar' ? arabicStrings[s] ?? s : s;
        await (() async {
          for (
            var i = 0;
            i < 100 && find.text('Move regression').evaluate().isEmpty;
            i++
          ) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 50)),
            );
            // Advance the virtual frame clock too: the opening now completes
            // one finite cycle before exposing recent-project controls.
            await tester.pump(const Duration(milliseconds: 50));
          }
        })();
        expect(find.text('Move regression'), findsOneWidget);
        await tester.ensureVisible(find.text('Move regression'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Move regression'));
        await settle();
        final editor = tester
            .widgetList<BlocBuilder<EditorCubit, EditorState>>(
              find.byWidgetPredicate(
                (w) => w is BlocBuilder<EditorCubit, EditorState>,
              ),
            )
            .single
            .bloc!;
        Graphic current() =>
            editor.state.scene.graphics.firstWhere((g) => g.id == original.id);
        Offset screen(Offset point) {
          final surface = find.byType(DrawingSurface);
          final fit = tester.widget<DrawingSurface>(surface).fit;
          return (tester.renderObject(surface) as RenderBox).localToGlobal(
            point * fit,
          );
        }

        Future<void> drag(Offset from) async {
          await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
          final gesture = await tester.startGesture(
            from,
            kind: PointerDeviceKind.mouse,
          );
          await gesture.moveBy(const Offset(35, 24));
          await gesture.moveBy(const Offset(8, 3));
          await gesture.up();
          await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
          await settle();
        }

        // The previous legacy fallback resized an unselected element near its corner.
        await drag(
          screen(
            rotatePoint(
              original.rect.bottomRight - const Offset(2, 2),
              original.rect.center,
              original.rotation,
            ),
          ),
        );
        expect(current().width, original.width);
        expect(current().height, original.height);
        expect(current().rect.topLeft, isNot(original.rect.topLeft));
        editor.undo();
        await settle();
        expect(current().rect, original.rect);
        editor.select(original.id);
        await settle();
        // Resizing the workspace midway through an element drag keeps the last
        // valid edit and prevents deltas using the new canvas coordinate frame.
        final interrupted = await tester.startGesture(
          screen(current().rect.center),
          kind: PointerDeviceKind.mouse,
        );
        await interrupted.moveBy(const Offset(22, 12));
        await tester.pump();
        final safe = current();
        tester.view.physicalSize = Size(config.width + 40, 930);
        await tester.pump();
        await interrupted.moveBy(const Offset(80, 40));
        await interrupted.up();
        await settle();
        expect(current().rect, safe.rect);
        expect(current().rotation, safe.rotation);
        editor.undo();
        await settle();
        expect(current().rect, original.rect);
        tester.view.physicalSize = Size(config.width, 900);
        await settle();
        editor.select(original.id);
        await settle();

        await tester.ensureVisible(
          find.byKey(const ValueKey('move-selection-only')),
        );
        await tester.tap(find.byKey(const ValueKey('move-selection-only')));
        await tester.pumpAndSettle();
        final drawing = tester
            .widget<DrawingToolbar>(find.byType(DrawingToolbar))
            .cubit;
        expect(drawing.state.moveOnly, true);
        await tester.tap(find.byKey(const ValueKey('move-selection-only')));
        await tester.pumpAndSettle();
        expect(drawing.state.moveOnly, false);
        await tester.tap(find.byKey(const ValueKey('move-selection-only')));
        await tester.pumpAndSettle();
        expect(drawing.state.moveOnly, true);
        // Changing selection, from any surface, must end the temporary mode.
        editor.select(other.id);
        await tester.pumpAndSettle();
        expect(drawing.state.moveOnly, false);
        editor.select(original.id);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('move-selection-only')));
        await tester.pumpAndSettle();
        await tester.tapAt(screen(const Offset(700, 150)));
        // The existing double-tap editor recognizer resolves the single tap.
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pumpAndSettle();
        expect(drawing.state.moveOnly, false);
        expect(editor.state.selection, isEmpty);
        editor.select(original.id);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('move-selection-only')));
        await tester.pumpAndSettle();
        await tester.tapAt(screen(const Offset(100, -20)));
        await tester.pumpAndSettle();
        expect(drawing.state.moveOnly, false);
        expect(editor.state.selection, isEmpty);
        editor.select(original.id);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('move-selection-only')));
        await tester.pumpAndSettle();
        final before = current();
        // Even the exact resize target must move when Move only is active.
        await drag(screen(ResizeHandle.bottom.point(before)));
        expect(current().width, before.width);
        expect(current().height, before.height);
        expect(current().rotation, before.rotation);
        expect(current().svg, before.svg);
        expect(current().duration, before.duration);
        expect(current().rect.topLeft, isNot(before.rect.topLeft));
        final moved = current();
        editor.undo();
        await settle();
        expect(current().rect, before.rect);
        editor.redo();
        await settle();
        expect(current().rect, moved.rect);
        await tester.tap(find.byTooltip(tr('Zoom In')));
        await tester.pumpAndSettle();
        final zoomed = current();
        await drag(screen(ResizeHandle.top.point(zoomed)));
        expect(current().width, zoomed.width);
        expect(current().height, zoomed.height);
        final priorColorSvg = current().svg;
        await tester.ensureVisible(
          find.byTooltip('${tr('Drawing color')} #1565c0'),
        );
        await tester.tap(find.byTooltip('${tr('Drawing color')} #1565c0'));
        await settle();
        expect(current().svg, isNot(priorColorSvg));
        expect(current().svg, contains('stroke="#1565c0"'));
        expect(current().width, zoomed.width);
        expect(current().height, zoomed.height);
        drawing.choose(DrawingTool.zigzag);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text(tr('Edit shape')));
        await tester.tap(find.text(tr('Edit shape')));
        await tester.pumpAndSettle();
        final widthSlider = tester.widget<Slider>(find.byType(Slider).first);
        widthSlider.onChanged!(10);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byTooltip('#2E7D32'));
        await tester.tap(find.byTooltip('#2E7D32'));
        await tester.pumpAndSettle();
        expect(current().svg, contains('stroke="#1565c0"'));
        if (Platform.environment['MBSKETCH_MOVE_REVIEW'] == '1') {
          await tester.runAsync(() async {
            final image =
                await (snapshot.currentContext!.findRenderObject()
                        as RenderRepaintBoundary)
                    .toImage();
            try {
              final data = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final file = File(
                'artifacts/review/drawing-color-edit-0.8.105/${config.locale}-${config.width.toInt()}.png',
              );
              await file.parent.create(recursive: true);
              await file.writeAsBytes(data!.buffer.asUint8List());
            } finally {
              image.dispose();
            }
          });
        }
        await tester.tap(find.text(tr('Apply')));
        await settle();
        expect(current().svg, contains('stroke-width="10.0"'));
        expect(current().svg, contains('stroke="#2e7d32"'));
        expect(current().width, zoomed.width);
        expect(current().height, zoomed.height);
        editor.undo();
        await settle();
        expect(current().svg, contains('stroke-width="6"'));
        expect(current().svg, contains('stroke="#1565c0"'));
        drawing.choose(DrawingTool.select);
        editor.select(original.id);
        await tester.pumpAndSettle();
        final beforeDelete = current();
        await tester.ensureVisible(
          find.byKey(const ValueKey('delete-drawing-selection')),
        );
        await tester.tap(
          find.byKey(const ValueKey('delete-drawing-selection')),
        );
        await settle();
        expect(editor.state.scene.graphics.map((g) => g.id), [
          locked.id,
          other.id,
        ]);
        editor.undo();
        await settle();
        expect(current().rect, beforeDelete.rect);
        expect(editor.state.scene.graphics.first.toJson(), locked.toJson());
        // Returning to normal selection keeps deliberate resize gestures available.
        editor.select(original.id);
        drawing.choose(DrawingTool.select);
        await tester.pumpAndSettle();
        final resizeBefore = current();
        await drag(screen(ResizeHandle.right.point(resizeBefore)));
        expect(current().width, isNot(resizeBefore.width));
        editor.select(original.id);
        editor.select(other.id, additive: true);
        drawing.choose(DrawingTool.select, moveOnly: true);
        await tester.pumpAndSettle();
        final grouped = {for (final g in editor.state.scene.graphics) g.id: g};
        await drag(screen(ResizeHandle.bottom.point(current())));
        for (final g in editor.state.scene.graphics.where(
          (g) => editor.state.selection.contains(g.id),
        )) {
          expect(g.width, grouped[g.id]!.width);
          expect(g.height, grouped[g.id]!.height);
          expect(g.rect.topLeft, isNot(grouped[g.id]!.rect.topLeft));
        }
        drawing.choose(DrawingTool.select);
        await tester.pumpAndSettle();
        final groupResizeBefore = current();
        final frame = editor.state.scene.graphics.firstWhere(
          (g) => g.id == other.id,
        );
        await drag(screen(ResizeHandle.bottomRight.point(frame)));
        expect(current().width, isNot(groupResizeBefore.width));
        editor.undo();
        await settle();
        expect(current().rect, groupResizeBefore.rect);
        expect(editor.state.scene.graphics.first.toJson(), locked.toJson());
        editor.select(original.id);
        await settle();
        await tester.ensureVisible(
          find.byKey(const ValueKey('focus-element-action')),
        );
        await tester.tap(find.byKey(const ValueKey('focus-element-action')));
        await tester.pumpAndSettle();
        if (Platform.environment['MBSKETCH_FOCUS_REVIEW'] == '1') {
          await tester.runAsync(() async {
            final image =
                await (snapshot.currentContext!.findRenderObject()
                        as RenderRepaintBoundary)
                    .toImage();
            try {
              final data = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final file = File(
                'artifacts/review/focus-segment-0.8.107/focus-${config.locale}-${config.width.toInt()}.png',
              );
              await file.parent.create(recursive: true);
              await file.writeAsBytes(data!.buffer.asUint8List());
            } finally {
              image.dispose();
            }
          });
        }
        final beforeFocus = editor.state.project;
        Future<void> cameraAction(String label) async {
          final action = find.descendant(
            of: find.byType(CameraPanel),
            matching: find.text(tr(label)),
          );
          await tester.ensureVisible(action);
          await tester.tap(action);
          await tester.pump();
        }

        final frameWidth = tester
            .getSize(find.byKey(const ValueKey('camera-edit-frame')))
            .width;
        final padding = find.byWidgetPredicate(
          (w) => w is NumericField && w.label == 'Space around selection',
        );
        await tester.ensureVisible(padding);
        await tester.enterText(
          find.descendant(of: padding, matching: find.byType(TextFormField)),
          '0.8',
        );
        await tester.pump();
        final wider = tester
            .getSize(find.byKey(const ValueKey('camera-edit-frame')))
            .width;
        expect(wider, greaterThan(frameWidth));
        await cameraAction('Preview movement');
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          tester.widget<CameraCanvas>(find.byType(CameraCanvas)).clock.value,
          greaterThan(0),
        );
        expect(editor.state.project, same(beforeFocus));
        await cameraAction('Cancel');
        await tester.pumpAndSettle();
        expect(editor.state.project, same(beforeFocus));
        await tester.tap(find.byKey(const ValueKey('focus-element-action')));
        await tester.pumpAndSettle();
        await cameraAction('Save movement');
        await settle();
        expect(editor.state.scene.cameras.length, 3);
        if (config.locale == 'en' && config.width == 1360) {
          await tester.tap(find.byKey(const ValueKey('focus-element-action')));
          await tester.pumpAndSettle();
          final enable = find.widgetWithText(SwitchListTile, tr('Enabled'));
          await tester.ensureVisible(enable);
          await tester.tap(enable);
          await cameraAction('Save movement');
          await settle();
          expect(editor.state.scene.cameras.every((c) => !c.enabled), true);
          editor.undo();
          await settle();
          expect(editor.state.scene.cameras.every((c) => c.enabled), true);
          editor.select(original.id);
          await settle();
          await tester.tap(find.byKey(const ValueKey('focus-element-action')));
          await tester.pumpAndSettle();
          await cameraAction('Delete movement');
          await settle();
          expect(editor.state.scene.cameras, isEmpty);
          expect(current().id, original.id);
          editor.undo();
          editor.select(original.id);
          await settle();
          expect(
            FocusEffect.of(editor.state.scene.cameras.first)!.enabled,
            true,
          );
        }
        final focusedProject = editor.state.project;
        editor.saved();
        await tester.ensureVisible(
          find.byKey(const ValueKey('preview-selection-action')),
        );
        await tester.tap(
          find.byKey(const ValueKey('preview-selection-action')),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byType(RangeSlider), findsNothing);
        expect(editor.dirty, false);
        await tester.tap(find.byIcon(Icons.timelapse));
        await tester.pumpAndSettle();
        expect(find.byType(RangeSlider), findsOneWidget);
        tester.widget<RangeSlider>(find.byType(RangeSlider)).onChanged!(
          const RangeValues(1.1, 1.4),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byType(SwitchListTile));
        await tester.tap(find.byType(SwitchListTile));
        await tester.pumpAndSettle();
        if (Platform.environment['MBSKETCH_FOCUS_REVIEW'] == '1') {
          await tester.runAsync(() async {
            final image =
                await (snapshot.currentContext!.findRenderObject()
                        as RenderRepaintBoundary)
                    .toImage();
            try {
              final data = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final file = File(
                'artifacts/review/focus-segment-0.8.107/range-${config.locale}-${config.width.toInt()}.png',
              );
              await file.parent.create(recursive: true);
              await file.writeAsBytes(data!.buffer.asUint8List());
            } finally {
              image.dispose();
            }
          });
        }
        await tester.tap(find.text(tr('Preview')).last);
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        final rangedPaint =
            tester
                    .widget<CustomPaint>(
                      find.byWidgetPredicate(
                        (w) =>
                            w is CustomPaint &&
                            w.painter is ScenePainter &&
                            (w.painter! as ScenePainter).clock != null,
                      ),
                    )
                    .painter!
                as ScenePainter;
        expect(rangedPaint.time, inInclusiveRange(1.1, 1.4));
        expect(editor.state.project, same(focusedProject));
        expect(editor.dirty, false);
        expect(find.text(tr('Loop range')), findsOneWidget);
        await tester.tap(find.byIcon(Icons.timelapse));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextFormField).first, '1.20');
        await tester.tap(find.text(tr('Cancel')));
        await tester.pump(const Duration(milliseconds: 400));
        // The single timeline playback control resumes after cancelling range settings.
        expect(find.byTooltip(tr('Pause')), findsOneWidget);
        expect(
          find.byWidgetPredicate((w) => w is Text && w.data == '00:01.10'),
          findsOneWidget,
        );
        expect(editor.state.project, same(focusedProject));
        expect(editor.dirty, false);
        if (Platform.environment['MBSKETCH_TIMELINE_REVIEW'] == '1') {
          tester
              .widget<TimelineStrip>(find.byType(TimelineStrip))
              .view!
              .fit(TimelineFit.selection, 1.1, 1.4);
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pump(const Duration(milliseconds: 400));
          expect(find.byType(Dialog), findsNothing);
          await tester.runAsync(() async {
            final image =
                await (snapshot.currentContext!.findRenderObject()
                        as RenderRepaintBoundary)
                    .toImage();
            try {
              final data = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final file = File(
                'artifacts/review/timeline-0.8.109/editor-${config.locale}-${config.width.toInt()}.png',
              );
              await file.parent.create(recursive: true);
              await file.writeAsBytes(data!.buffer.asUint8List());
            } finally {
              image.dispose();
            }
          });
        }

        await tester.tap(find.byTooltip(tr('Pause')).first);
        await tester.pump();
        final pausedRange = rangedPaint.time;
        await tester.pump(const Duration(milliseconds: 200));
        expect(rangedPaint.time, pausedRange);
        tester.widget<TimelineStrip>(find.byType(TimelineStrip)).onSeek!(1.4);
        await tester.pump();
        expect(rangedPaint.time, 1.4);
        await tester.tap(find.byKey(const ValueKey('timeline-play')));
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(rangedPaint.time, inInclusiveRange(1.1, 1.4));
        editor.select(other.id);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<TimelineStrip>(find.byType(TimelineStrip))
              .previewRange!
              .start,
          isNot(1.1),
        );
        expect(find.byTooltip(tr('Pause')), findsNothing);
        editor.undo();
        await settle();
        expect(editor.state.scene.cameras, isEmpty);
        if (config.locale == 'en' && config.width == 1360) {
          await tester.tap(find.byKey(const ValueKey('timeline-fit-project')));
          await tester.pump();
          await tester.tap(find.text('Preview'));
          for (var i = 0; i < 8; i++) {
            await tester.pump(const Duration(milliseconds: 16));
          }
          final strip = tester.widget<TimelineStrip>(
            find.byType(TimelineStrip),
          );
          final paint =
              tester
                      .widget<CustomPaint>(
                        find.byWidgetPredicate(
                          (w) =>
                              w is CustomPaint &&
                              w.painter is ScenePainter &&
                              (w.painter! as ScenePainter).clock != null,
                        ),
                      )
                      .painter!
                  as ScenePainter;
          expect(paint.clock, isNotNull);
          final beforeTick = paint.clock!.value;
          await tester.pump(const Duration(milliseconds: 100));
          expect(paint.clock!.value, greaterThan(beforeTick));
          expect(
            identical(
              tester.widget<TimelineStrip>(find.byType(TimelineStrip)),
              strip,
            ),
            true,
          );
          await tester.tap(find.byTooltip('Pause').first);
          await tester.pump();
          final paused = paint.clock!.value;
          await tester.pump(const Duration(milliseconds: 100));
          expect(paint.clock!.value, paused);
          tester.widget<TimelineStrip>(find.byType(TimelineStrip)).onSeek!(1.1);
          await tester.pump();
          expect(paint.clock!.value, 1.1);
          await tester.tap(find.byTooltip('Stop Preview'));
          await tester.pumpAndSettle();
        }
        if (config.locale == 'en' && config.width == 1360) {
          editor.addScene();
          editor.selectScene(0);
          editor.select(original.id);
          await settle();
          await tester.ensureVisible(
            find.byKey(const ValueKey('focus-element-action')),
          );
          await tester.tap(find.byKey(const ValueKey('focus-element-action')));
          await tester.pumpAndSettle();
          editor.selectScene(1);
          await cameraAction('Save movement');
          await settle();
          expect(editor.state.scene.graphics, isEmpty);
          expect(editor.state.scene.cameras, isEmpty);
          expect(editor.state.project.scenes.first.cameras, isEmpty);
          editor.selectScene(0);
          editor.select(original.id);
          await settle();
          await tester.ensureVisible(
            find.byKey(const ValueKey('preview-selection-action')),
          );
          await tester.tap(
            find.byKey(const ValueKey('preview-selection-action')),
          );
          await tester.pump(const Duration(milliseconds: 100));
          await tester.tap(find.byIcon(Icons.timelapse));
          await tester.pumpAndSettle();
          editor.selectScene(1);
          await tester.tap(find.text(tr('Preview')).last);
          await tester.pumpAndSettle();
          expect(
            tester
                .widget<TimelineStrip>(find.byType(TimelineStrip))
                .previewRange,
            isNull,
          );
          expect(find.byTooltip(tr('Pause')), findsNothing);
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await settle();
      },
    );
  }
}
