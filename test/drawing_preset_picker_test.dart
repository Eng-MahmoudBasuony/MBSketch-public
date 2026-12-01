import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mbsketch/features/drawing/presentation/drawing_canvas/drawing_surface.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/drawing/application/drawing_cubit.dart';
import 'package:mbsketch/features/drawing/domain/drawing_stroke.dart';
import 'package:mbsketch/features/drawing/presentation/drawing_canvas/widgets/drawing_toolbar.dart';
import 'package:mbsketch/features/drawing/domain/drawing_tool_catalog.dart';
import 'package:mbsketch/l10n/app_strings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final font in [
      ('Inter', 'assets/fonts/Inter-Regular.ttf'),
      ('Tajawal', 'assets/fonts/Tajawal-Regular.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(font.$1)..addFont(rootBundle.load(font.$2))).load();
    }
  });
  test(
    'catalog covers each tool once and every category has localized labels',
    () {
      final tools = [
        ...DrawingToolCatalog.basicTools,
        ...DrawingToolCatalog.presets.map((p) => p.tool),
      ];
      expect(tools.toSet().length, tools.length);
      expect(tools.toSet(), DrawingTool.values.toSet());
      for (final category in DoodleCategory.values) {
        expect(DrawingToolCatalog.inCategory(category), isNotEmpty);
        expect(arabicStrings[category.label], isNotEmpty);
        for (final preset in DrawingToolCatalog.inCategory(category)) {
          expect(DrawingToolCatalog.preset(preset.tool), same(preset));
          expect(drawingToolLabel(preset.tool), preset.label);
          expect(arabicStrings[preset.label], isNotEmpty);
        }
      }
    },
  );

  testWidgets('dismissing a picker over the canvas cannot draw a stroke', (
    tester,
  ) async {
    final c = DrawingCubit()..choose(DrawingTool.doubleUnderline);
    final strokes = <DrawingStroke>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Stack(
            children: [
              Positioned.fill(
                child: BlocBuilder<DrawingCubit, DrawingState>(
                  bloc: c,
                  builder: (_, state) => DrawingSurface(
                    cubit: c,
                    sceneId: 'scene',
                    boardSize: const Size(800, 600),
                    fit: 1,
                    enabled: state.enabled,
                    onStroke: strokes.add,
                    child: const ColoredBox(color: Colors.white),
                  ),
                ),
              ),
              Positioned(
                bottom: 8,
                left: 8,
                right: 8,
                child: Center(child: DrawingToolbar(cubit: c)),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('drawing-presets-button')));
    await tester.pumpAndSettle();
    final pointer = await tester.startGesture(const Offset(20, 20));
    await pointer.moveBy(const Offset(80, 50));
    await pointer.up();
    await tester.pumpAndSettle();
    expect(strokes, isEmpty);
    expect(c.state.points, isEmpty);
    expect(c.state.tool, DrawingTool.doubleUnderline);
    // The next intentional canvas gesture must still draw normally.
    await tester.dragFrom(const Offset(20, 20), const Offset(80, 50));
    await tester.pumpAndSettle();
    expect(strokes.length, 1);
    await tester.pumpWidget(const SizedBox());
    await c.close();
  });

  testWidgets(
    'removing an open picker restores drawing without changing the selected ink',
    (tester) async {
      final c = DrawingCubit()
        ..choose(DrawingTool.spiral)
        ..configure(const DrawingStyle(color: 0xff8647c9, width: 8));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: DrawingToolbar(cubit: c)),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('drawing-presets-button')));
      await tester.pumpAndSettle();
      expect(c.state.pickerOpen, isTrue);
      expect(c.state.enabled, isFalse);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(c.state.pickerOpen, isFalse);
      expect(c.state.enabled, isTrue);
      expect(c.state.tool, DrawingTool.spiral);
      expect(c.state.style.color, 0xff8647c9);
      expect(c.state.style.width, 8);
      expect(tester.takeException(), isNull);
      await c.close();
    },
  );

  for (final config in [
    (locale: 'en', dark: false, width: 800.0),
    (locale: 'ar', dark: true, width: 800.0),
    (locale: 'en', dark: true, width: 320.0),
    (locale: 'ar', dark: false, width: 320.0),
  ]) {
    testWidgets(
      'categorized picker selection and dismissal ${config.locale} ${config.dark} ${config.width}',
      (tester) async {
        final previousShadows = debugDisableShadows;
        debugDisableShadows = false;
        try {
          tester.view.physicalSize = Size(config.width, 600);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final c = DrawingCubit()
            ..choose(DrawingTool.doubleUnderline)
            ..configure(const DrawingStyle(color: 0xff8647c9, width: 8));
          final snapshot = GlobalKey();
          var canvasTaps = 0;
          String tr(String label) =>
              config.locale == 'ar' ? arabicStrings[label] ?? label : label;
          await tester.pumpWidget(
            RepaintBoundary(
              key: snapshot,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                locale: Locale(config.locale),
                supportedLocales: const [Locale('en'), Locale('ar')],
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                theme: ThemeData(
                  colorSchemeSeed: const Color(0xff2563eb),
                  brightness: config.dark ? Brightness.dark : Brightness.light,
                  useMaterial3: false,
                  visualDensity: VisualDensity.compact,
                  fontFamily: 'Inter',
                  fontFamilyFallback: const ['Tajawal'],
                ),
                home: Scaffold(
                  body: Stack(
                    children: [
                      Positioned.fill(
                        child: GestureDetector(
                          onTap: () => canvasTaps++,
                          child: const ColoredBox(color: Colors.transparent),
                        ),
                      ),
                      Positioned(
                        left: 8,
                        right: 8,
                        bottom: 8,
                        child: Center(child: DrawingToolbar(cubit: c)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          // Narrow toolbars retain horizontal scrolling rather than losing tools.
          final button = find.byKey(const ValueKey('drawing-presets-button'));
          await tester.ensureVisible(button);
          await tester.tap(button);
          await tester.pumpAndSettle();
          expect(find.text(tr('Doodle library')), findsOneWidget);
          expect(
            find.byKey(const ValueKey('doodle-preset-doubleUnderline')),
            findsOneWidget,
          );
          final panel = tester.getRect(find.text(tr('Doodle library')));
          expect(panel.top, lessThan(tester.getRect(button).top));
          expect(tester.takeException(), isNull);
          final directory = Platform.environment['MBSKETCH_PICKER_REVIEW'];
          if (directory != null) {
            await tester.runAsync(() async {
              final boundary =
                  snapshot.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary;
              final image = await boundary.toImage(pixelRatio: 2);
              try {
                await Directory(directory).create(recursive: true);
                await File(
                  '$directory/${config.locale}-${config.width.toInt()}-${config.dark ? 'dark' : 'light'}.png',
                ).writeAsBytes(
                  (await image.toByteData(format: ui.ImageByteFormat.png))!
                      .buffer
                      .asUint8List(),
                );
              } finally {
                image.dispose();
              }
            });
          }
          for (final category in DoodleCategory.values) {
            final navigation = find.text(tr(category.label));
            await tester.ensureVisible(navigation);
            await tester.tap(navigation);
            await tester.pumpAndSettle();
            expect(c.state.tool, DrawingTool.doubleUnderline);
            expect(c.state.style.color, 0xff8647c9);
            expect(
              find.byKey(ValueKey('doodle-grid-${category.name}')),
              findsOneWidget,
            );
            for (final preset in DrawingToolCatalog.inCategory(category)) {
              final tile = find.byKey(
                ValueKey('doodle-preset-${preset.tool.name}'),
              );
              if (tile.evaluate().isEmpty) {
                await tester.scrollUntilVisible(
                  tile,
                  80,
                  scrollable: find.descendant(
                    of: find.byKey(ValueKey('doodle-grid-${category.name}')),
                    matching: find.byType(Scrollable),
                  ),
                );
              }
              expect(tile, findsOneWidget);
            }
          }
          await tester.tap(
            find.byKey(const ValueKey('doodle-preset-scribble')),
          );
          await tester.pumpAndSettle();
          expect(c.state.tool, DrawingTool.scribble);
          expect(c.state.enabled, isTrue);
          expect(c.state.style.width, 8);
          expect(find.text(tr('Doodle library')), findsNothing);
          await tester.tap(button);
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('doodle-grid-shading')),
            findsOneWidget,
          );
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pumpAndSettle();
          expect(find.text(tr('Doodle library')), findsNothing);
          expect(c.state.tool, DrawingTool.scribble);
          await tester.tap(button);
          await tester.pumpAndSettle();
          await tester.tapAt(const Offset(5, 5));
          await tester.pumpAndSettle();
          expect(find.text(tr('Doodle library')), findsNothing);
          expect(
            canvasTaps,
            0,
            reason: 'Dismissal must not start a canvas gesture',
          );
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
          await c.close();
        } finally {
          debugDisableShadows = previousShadows;
        }
      },
    );
  }
}
