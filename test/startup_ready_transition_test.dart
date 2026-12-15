import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/appearance/presentation/appearance/appearance_cubit.dart';
import 'package:mbsketch/features/startup/presentation/startup/startup_view.dart';
import 'package:mbsketch/features/design_system/presentation/theme/mbsketch_themes.dart';

Future<List<int>> pixel(WidgetTester tester, GlobalKey key) async {
  final boundary =
      key.currentContext!.findRenderObject() as RenderRepaintBoundary;
  final image = (await tester.runAsync(() => boundary.toImage(pixelRatio: 1)))!;
  try {
    final bytes = (await tester.runAsync(
      () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
    ))!;
    return bytes.buffer.asUint8List(bytes.offsetInBytes, 4).toList();
  } finally {
    image.dispose();
  }
}

List<int> rgba(Color color) {
  final value = color.toARGB32();
  return [
    (value >> 16) & 255,
    (value >> 8) & 255,
    value & 255,
    (value >> 24) & 255,
  ];
}

void main() {
  for (final brightness in Brightness.values) {
    for (final palette in AppearancePalette.values) {
      testWidgets(
        'ready fade stays opaque in ${brightness.name}/${palette.name}',
        (tester) async {
          final theme = MBSketchThemes.build(brightness, 'en', palette);
          final key = GlobalKey();
          const foreground = Color(0xffe040a0);
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              home: Center(
                child: RepaintBoundary(
                  key: key,
                  child: const SizedBox(
                    width: 32,
                    height: 32,
                    child: StartupReadyTransition(
                      child: ColoredBox(color: foreground),
                    ),
                  ),
                ),
              ),
            ),
          );
          expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, 0);
          expect(
            await pixel(tester, key),
            rgba(theme.scaffoldBackgroundColor),
            reason: 'The first ready frame must paint its themed background even at destination opacity zero',
          );
          await tester.pump(const Duration(milliseconds: 80));
          final opacity = tester.widget<Opacity>(find.byType(Opacity)).opacity;
          expect(opacity, greaterThan(0));
          expect(opacity, lessThan(1));
          final midway = await pixel(tester, key);
          expect(
            midway[3],
            255,
            reason: 'Mid-fade must not expose the native window underneath',
          );
          final bg = rgba(theme.scaffoldBackgroundColor);
          final fg = rgba(foreground);
          for (var channel = 0; channel < 3; channel++) {
            expect(
              midway[channel],
              closeTo(fg[channel] * opacity + bg[channel] * (1 - opacity), 2),
            );
          }
          await tester.pump(const Duration(milliseconds: 80));
          expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, 1);
          expect(await pixel(tester, key), rgba(foreground));
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  }

  testWidgets(
    'the opaque fade does not replace the mounted input or request focus',
    (tester) async {
      final controller = TextEditingController(text: 'draft');
      final focus = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focus.dispose);
      final fieldKey = GlobalKey();
      Widget host(Brightness brightness) => MaterialApp(
        theme: MBSketchThemes.build(
          brightness,
          'en',
          AppearancePalette.reference,
        ),
        home: Material(
          child: StartupReadyTransition(
            child: TextField(
              key: fieldKey,
              controller: controller,
              focusNode: focus,
            ),
          ),
        ),
      );
      await tester.pumpWidget(host(Brightness.light));
      final mountedState = fieldKey.currentState;
      expect(mountedState, isNotNull);
      expect(focus.hasFocus, false);
      focus.requestFocus();
      await tester.pump();
      controller.selection = const TextSelection(
        baseOffset: 1,
        extentOffset: 4,
      );
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpWidget(host(Brightness.dark));
      expect(identical(fieldKey.currentState, mountedState), true);
      expect(focus.hasFocus, true);
      expect(controller.text, 'draft');
      expect(
        controller.selection,
        const TextSelection(baseOffset: 1, extentOffset: 4),
      );
      await tester.pump(const Duration(milliseconds: 80));
      expect(identical(fieldKey.currentState, mountedState), true);
      expect(focus.hasFocus, true);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
