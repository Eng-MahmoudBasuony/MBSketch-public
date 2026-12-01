import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/drawing/application/drawing_cubit.dart';
import 'package:mbsketch/features/drawing/domain/drawing_stroke.dart';
import 'package:mbsketch/features/drawing/presentation/drawing_canvas/widgets/drawing_toolbar.dart';
import 'package:mbsketch/l10n/app_strings.dart';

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
  for (final config in [
    (locale: 'en', width: 800.0, dark: false),
    (locale: 'ar', width: 800.0, dark: true),
    (locale: 'en', width: 320.0, dark: true),
    (locale: 'ar', width: 320.0, dark: false),
  ]) {
    testWidgets(
      'favorite stars filter and select ${config.locale} ${config.width}',
      (tester) async {
        tester.view.physicalSize = Size(config.width, 600);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final shadows = debugDisableShadows;
        debugDisableShadows = false;
        final cubit = DrawingCubit()
          ..choose(DrawingTool.doubleUnderline)
          ..configure(const DrawingStyle(color: 0xff8647c9, width: 8));
        try {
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
                  useMaterial3: false,
                  colorSchemeSeed: const Color(0xff2563eb),
                  brightness: config.dark ? Brightness.dark : Brightness.light,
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
                        bottom: 8,
                        left: 8,
                        right: 8,
                        child: Center(child: DrawingToolbar(cubit: cubit)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          await tester.ensureVisible(find.byTooltip(tr('Doodle presets')));
          await tester.tap(find.byTooltip(tr('Doodle presets')));
          await tester.pumpAndSettle();
          final favorites = find.byKey(
            const ValueKey('doodle-category-favorites'),
          );
          await tester.ensureVisible(favorites);
          await tester.tap(favorites);
          await tester.pumpAndSettle();
          expect(
            find.text(tr('Star a shape to find it here.')),
            findsOneWidget,
          );
          await tester.tap(find.text(tr('Browse shapes')));
          await tester.pumpAndSettle();
          final star = find.byKey(
            const ValueKey('doodle-favorite-wavyUnderline'),
          );
          await tester.ensureVisible(star);
          await tester.tap(star);
          await tester.pumpAndSettle();
          expect(cubit.state.tool, DrawingTool.doubleUnderline);
          expect(cubit.state.pickerOpen, isTrue);
          expect(cubit.favorites.state.tools, {DrawingTool.wavyUnderline});
          expect(canvasTaps, 0);
          await tester.ensureVisible(favorites);
          await tester.tap(favorites);
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('doodle-preset-wavyUnderline')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('doodle-preset-doubleUnderline')),
            findsNothing,
          );
          final directory = Platform.environment['MBSKETCH_FAVORITES_REVIEW'];
          if (directory != null) {
            await tester.runAsync(() async {
              final boundary =
                  snapshot.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary;
              final image = await boundary.toImage(pixelRatio: 2);
              try {
                await Directory(directory).create(recursive: true);
                await File(
                  '$directory/${config.locale}-${config.width.toInt()}.png',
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
          await tester.tap(star);
          await tester.pumpAndSettle();
          expect(
            find.text(tr('Star a shape to find it here.')),
            findsOneWidget,
          );
          expect(cubit.state.pickerOpen, isTrue);
          await tester.tap(find.text(tr('Browse shapes')));
          await tester.pumpAndSettle();
          await tester.ensureVisible(star);
          await tester.tap(star);
          await tester.pumpAndSettle();
          await tester.ensureVisible(favorites);
          await tester.tap(favorites);
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey('doodle-preset-wavyUnderline')),
          );
          await tester.pumpAndSettle();
          expect(cubit.state.tool, DrawingTool.wavyUnderline);
          expect(cubit.state.enabled, isTrue);
          expect(cubit.state.style.color, 0xff8647c9);
          expect(cubit.state.style.width, 8);
          expect(canvasTaps, 0);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        } finally {
          await cubit.close();
          debugDisableShadows = shadows;
        }
      },
    );
  }
}
