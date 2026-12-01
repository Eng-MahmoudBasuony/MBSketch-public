import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/drawing/application/drawing_cubit.dart';
import 'package:mbsketch/features/drawing/domain/drawing_geometry.dart';
import 'package:mbsketch/features/drawing/presentation/element_editor/drawing_shape_editor.dart';
import 'package:mbsketch/features/drawing/domain/drawing_stroke.dart';
import 'package:mbsketch/features/drawing/presentation/drawing_canvas/widgets/drawing_toolbar.dart';
import 'package:mbsketch/features/drawing/domain/editable_drawing.dart';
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
      'shape draft apply/cancel/reset ${config.locale} ${config.width}',
      (tester) async {
        tester.view.physicalSize = Size(config.width, 700);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final oldShadows = debugDisableShadows;
        debugDisableShadows = false;
        try {
          final graphic = DrawingGeometry.graphic(
            DrawingStroke(
              tool: DrawingTool.curvedArrow,
              style: const DrawingStyle(color: 0xff8647c9, width: 6),
              points: const [Offset(100, 100), Offset(500, 240)],
            ),
            name: 'Arrow',
          );
          final descriptor = EditableDrawing.of(graphic)!;
          final cubit = DrawingCubit();
          final snapshot = GlobalKey();
          DrawingShapeOptions? result;
          String tr(String label) =>
              config.locale == 'ar' ? arabicStrings[label] ?? label : label;
          await tester.pumpWidget(
            RepaintBoundary(
              key: snapshot,
              child: MaterialApp(
                locale: Locale(config.locale),
                supportedLocales: const [Locale('en'), Locale('ar')],
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                debugShowCheckedModeBanner: false,
                theme: ThemeData(
                  useMaterial3: false,
                  brightness: config.dark ? Brightness.dark : Brightness.light,
                  fontFamily: 'Inter',
                  fontFamilyFallback: const ['Tajawal'],
                ),
                home: Scaffold(
                  body: Builder(
                    builder: (context) => Center(
                      child: DrawingToolbar(
                        cubit: cubit,
                        onEditShape: () async {
                          result = await showDialog<DrawingShapeOptions>(
                            context: context,
                            builder: (_) =>
                                DrawingShapeEditor(drawing: descriptor),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.ensureVisible(find.text(tr('Edit shape')));
          await tester.tap(find.text(tr('Edit shape')));
          await tester.pumpAndSettle();
          final gesture = await tester.startGesture(
            tester.getCenter(find.byTooltip(tr('Curvature'))),
          );
          await gesture.moveBy(const Offset(0, -25));
          await gesture.moveBy(const Offset(0, -30));
          await gesture.up();
          await tester.pumpAndSettle();
          expect(
            tester.widget<Slider>(find.byType(Slider).first).value,
            greaterThan(1),
          );
          expect(EditableDrawing.of(graphic)!.stroke.options.curvature, 1);
          final headGesture = await tester.startGesture(
            tester.getCenter(find.byTooltip(tr('Arrowhead size'))),
          );
          await headGesture.moveBy(const Offset(-25, 0));
          await headGesture.moveBy(const Offset(-20, 0));
          await headGesture.up();
          await tester.pumpAndSettle();
          expect(
            tester.widget<Slider>(find.byType(Slider).last).value,
            greaterThan(1),
          );

          final directory = Platform.environment['MBSKETCH_SHAPE_REVIEW'];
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
          await tester.tap(find.text(tr('Cancel')));
          await tester.pumpAndSettle();
          expect(result, isNull);
          await tester.ensureVisible(find.text(tr('Edit shape')));
          await tester.tap(find.text(tr('Edit shape')));
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.byType(SwitchListTile));
          await tester.tap(find.byType(SwitchListTile));
          await tester.pumpAndSettle();
          await tester.tap(find.text(tr('Apply')));
          await tester.pumpAndSettle();
          expect(result!.reverse, isTrue);
          await tester.ensureVisible(find.text(tr('Edit shape')));
          await tester.tap(find.text(tr('Edit shape')));
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text(tr('Reset shape')));
          await tester.tap(find.text(tr('Reset shape')));
          await tester.pumpAndSettle();
          await tester.tap(find.text(tr('Apply')));
          await tester.pumpAndSettle();
          expect(result!.isDefault, isTrue);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
          await cubit.close();
        } finally {
          debugDisableShadows = oldShadows;
        }
      },
    );
  }
}
