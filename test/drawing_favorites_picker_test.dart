import 'support/favorites_toolbar.dart';
import 'support/arb_catalog.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/drawing/domain/sessions/drawing_cubit.dart';
import 'package:mbsketch/features/drawing/domain/drawing_stroke.dart';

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
              config.locale == 'ar' ? arbArabicStrings[label] ?? label : label;
          await showFavoritesToolbar(
            tester,
            config: config,
            snapshot: snapshot,
            cubit: cubit,
            onCanvasTap: () => canvasTaps++,
          );
          final presets = find.byKey(const ValueKey('drawing-presets-button'));
          final tooltip = tr(config.width == 320 ? 'Shapes' : 'Doodle presets');
          expect(
            find.ancestor(of: presets, matching: find.byTooltip(tooltip)),
            findsOneWidget,
          );
          await tester.ensureVisible(presets);
          await tester.tap(presets);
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
          await captureFavorites(tester, snapshot, config.locale, config.width);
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
