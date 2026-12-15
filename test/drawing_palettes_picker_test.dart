import 'support/arb_catalog.dart';

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/drawing/domain/sessions/drawing_cubit.dart';
import 'package:mbsketch/features/drawing/domain/drawing_stroke.dart';
import 'package:mbsketch/features/drawing/presentation/drawing_canvas/widgets/drawing_toolbar.dart';

import 'drawing_palettes_test.dart' as fixtures;

void main() {
  setUpAll(() async {
    for (final font in [
      ('Inter', 'assets/fonts/Inter-Regular.ttf'),
      ('Tajawal', 'assets/fonts/Tajawal-Regular.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(font.$1)..addFont(rootBundle.load(font.$2))).load();
    }
  });

  testWidgets('palette load/save errors expose retry without losing input', (
    tester,
  ) async {
    final store = fixtures.Store()..failRead = true;
    final c = DrawingCubit(palettesStore: store)..choose(DrawingTool.line);
    await c.palettes.ready;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: DrawingToolbar(cubit: c)),
      ),
    );
    await tester.tap(find.byTooltip('Custom color'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Saved palettes'));
    await tester.pumpAndSettle();
    expect(find.text('Could not load palettes'), findsOneWidget);
    expect(find.byKey(const ValueKey('save-drawing-palette')), findsNothing);
    store.failRead = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const ValueKey('save-drawing-palette')),
    );
    await tester.tap(find.byKey(const ValueKey('save-drawing-palette')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('palette-name')),
      'Recovered',
    );
    store.failWrite = true;
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Could not save palettes'), findsOneWidget);
    expect(c.palettes.state.palettes.single.name, 'Recovered');
    store.failWrite = false;
    await tester.ensureVisible(find.text('Retry'));
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Could not save palettes'), findsNothing);
    expect(store.saved.single.name, 'Recovered');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    await c.close();
  });
  testWidgets(
    'palette capacity disables save and confirmed removal enables it',
    (tester) async {
      final c = DrawingCubit()..choose(DrawingTool.line);
      for (var i = 0; i < 12; i++) {
        c.palettes.save('Palette $i', [i]);
      }
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: DrawingToolbar(cubit: c)),
        ),
      );
      await tester.tap(find.byTooltip('Custom color'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Saved palettes'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextButton>(
              find.descendant(
                of: find.byKey(const ValueKey('save-drawing-palette')),
                matching: find.byType(TextButton),
              ),
            )
            .onPressed,
        isNull,
      );
      expect(
        find.text('Up to 12 palettes. Delete one to save another.'),
        findsOneWidget,
      );
      await tester.ensureVisible(find.byTooltip('Delete palette'));
      await tester.tap(find.byTooltip('Delete palette'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextButton>(
              find.descendant(
                of: find.byKey(const ValueKey('save-drawing-palette')),
                matching: find.byType(TextButton),
              ),
            )
            .onPressed,
        isNotNull,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      await c.close();
    },
  );
  for (final config in [
    (locale: 'en', width: 800.0, dark: false),
    (locale: 'ar', width: 800.0, dark: true),
    (locale: 'en', width: 320.0, dark: true),
    (locale: 'ar', width: 320.0, dark: false),
  ]) {
    testWidgets(
      'saved palettes complete workflow ${config.locale} ${config.width}',
      (tester) async {
        tester.view.physicalSize = Size(config.width, 700);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final c = DrawingCubit()
          ..choose(DrawingTool.curvedArrow)
          ..configure(const DrawingStyle(color: 0xff8647c9, width: 8));
        for (final color in [
          0xffffffff,
          0xff000000,
          0xff1565c0,
          0xffd32f2f,
          0xff2e7d32,
          0xffef6c00,
          0xff123456,
        ]) {
          c.recentColors.record(color);
        }
        final snapshot = GlobalKey();
        String tr(String s) =>
            config.locale == 'ar' ? arbArabicStrings[s] ?? s : s;
        await tester.pumpWidget(
          RepaintBoundary(
            key: snapshot,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              locale: Locale(config.locale),
              supportedLocales: const [Locale('en'), Locale('ar')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              theme: ThemeData(
                brightness: config.dark ? Brightness.dark : Brightness.light,
                fontFamily: 'Inter',
                fontFamilyFallback: const ['Tajawal'],
              ),
              home: Scaffold(body: DrawingToolbar(cubit: c)),
            ),
          ),
        );
        Future<void> open() async {
          await tester.ensureVisible(find.byTooltip(tr('Custom color')));
          await tester.tap(find.byTooltip(tr('Custom color')));
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text(tr('Saved palettes')));
          await tester.tap(find.text(tr('Saved palettes')));
          await tester.pumpAndSettle();
        }

        Future<void> tapSave() async {
          await tester.ensureVisible(
            find.byKey(const ValueKey('save-drawing-palette')),
          );
          await tester.tap(find.byKey(const ValueKey('save-drawing-palette')));
          await tester.pumpAndSettle();
        }

        await open();
        expect(
          find.text(
            tr('Save your current and recent colors as a named palette.'),
          ),
          findsOneWidget,
        );
        await tester.enterText(find.byType(TextField), '123');
        await tapSave();
        expect(find.text(tr('Enter six HEX digits')), findsOneWidget);
        expect(find.byKey(const ValueKey('palette-name')), findsNothing);
        await tester.enterText(find.byType(TextField), 'ABCDEF');
        await tapSave();
        await tester.tap(find.text(tr('Save')));
        await tester.pumpAndSettle();
        expect(
          find.text(tr('Enter a palette name (up to 40 characters)')),
          findsOneWidget,
        );
        final name = config.locale == 'ar'
            ? 'لوحة ألوان للمشروع والتعليم والشرح'
            : 'Studio colors for artwork and diagrams';
        await tester.enterText(
          find.byKey(const ValueKey('palette-name')),
          name,
        );
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(c.palettes.state.palettes.single.name, name);
        expect(c.palettes.state.palettes.single.colors.first, 0xffabcdef);
        expect(c.palettes.state.palettes.single.colors.length, 8);
        expect(c.state.style.color, 0xff8647c9);
        await tapSave();
        await tester.enterText(
          find.byKey(const ValueKey('palette-name')),
          name,
        );
        await tester.tap(find.text(tr('Save')));
        await tester.pumpAndSettle();
        expect(
          find.text(tr('A palette with this name already exists')),
          findsOneWidget,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('palette-name')), findsNothing);
        await tester.ensureVisible(
          find.byKey(const ValueKey('palette-color-4294967295')),
        );
        await tester.tap(
          find.byKey(const ValueKey('palette-color-4294967295')),
        );
        await tester.pumpAndSettle();
        expect(c.state.style.color, 0xff8647c9);
        await tester.ensureVisible(find.byTooltip(tr('Delete palette')));
        await tester.tap(find.byTooltip(tr('Delete palette')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(tr('Cancel')).last);
        await tester.pumpAndSettle();
        expect(c.palettes.state.palettes.length, 1);
        if (Platform.environment['MBSKETCH_PALETTE_REVIEW'] == '1') {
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
                'artifacts/review/saved-palettes-0.8.99/${config.locale}-${config.width.toInt()}.png',
              );
              await file.parent.create(recursive: true);
              await file.writeAsBytes(data!.buffer.asUint8List());
            } finally {
              image.dispose();
            }
          });
        }
        await tester.tap(find.text(tr('Cancel')).last);
        await tester.pumpAndSettle();
        expect(c.state.style.color, 0xff8647c9);
        expect(c.palettes.state.palettes.length, 1);
        expect(c.recentColors.state.colors.contains(0xffabcdef), false);
        await open();
        await tester.ensureVisible(
          find.byKey(const ValueKey('palette-color-4294967295')),
        );
        await tester.tap(
          find.byKey(const ValueKey('palette-color-4294967295')),
        );
        await tester.tap(find.text(tr('Apply')));
        await tester.pumpAndSettle();
        expect(c.state.style.color, 0xffffffff);
        expect(c.state.style.width, 8);
        expect(c.state.tool, DrawingTool.curvedArrow);
        for (var i = 0; i < 10; i++) {
          await open();
          await tester.tap(find.text(tr('Cancel')));
          await tester.pumpAndSettle();
        }
        await open();
        await tester.ensureVisible(find.byTooltip(tr('Delete palette')));
        await tester.tap(find.byTooltip(tr('Delete palette')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(tr('Delete')));
        await tester.pumpAndSettle();
        expect(c.palettes.state.palettes, isEmpty);
        expect(c.state.style.color, 0xffffffff);
        await tester.tap(find.text(tr('Cancel')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await c.close();
        expect(c.palettes.isClosed, true);
      },
    );
  }
}
