import 'support/arb_catalog.dart';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/reference_studio/presentation/artwork_completion/artwork_completion_cubit.dart';
import 'package:mbsketch/features/reference_studio/presentation/artwork_completion/artwork_completion_dialog.dart';

import 'artwork_completion_test.dart' as helpers;

void main() {
  for (final config in [
    (1000.0, 'en', Brightness.light),
    (600.0, 'ar', Brightness.dark),
    (400.0, 'en', Brightness.dark),
    (400.0, 'ar', Brightness.light),
  ]) {
    testWidgets(
      'repair review respects ${config.$2} ${config.$3} at ${config.$1}',
      (tester) async {
        tester.view.physicalSize = Size(config.$1, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final cubit = await tester.runAsync(() async {
          final source = await helpers.png();
          final draft = ArtworkCompletionCubit(
            images: helpers.Images(await helpers.png(completed: true)),
            vectorizer: helpers.Tracer(),
            model: 'm',
          );
          await draft.load([
            helpers.reference('first', source),
            helpers.reference('second', source),
          ]);
          return draft;
        });
        addTearDown(cubit!.close);
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(config.$2),
            supportedLocales: const [Locale('en'), Locale('ar')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: ThemeData(brightness: config.$3),
            home: Scaffold(body: ArtworkCompletionDialog(cubit: cubit)),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final approvedLabel = config.$2 == 'ar'
            ? arbArabicStrings['Apply approved repairs']!
            : 'Apply approved repairs';
        final apply = find.widgetWithText(FilledButton, approvedLabel);
        expect(tester.widget<FilledButton>(apply).onPressed, isNull);
        cubit.setRegion(0, const Rect.fromLTWH(.5, .5, .5, .5));
        await tester.runAsync(
          () => cubit.generate(0, 'Complete the missing corner'),
        );
        cubit.approve(0, true);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(tester.widget<FilledButton>(apply).onPressed, isNotNull);
        final checkbox = tester.widget<CheckboxListTile>(
          find.byType(CheckboxListTile).last,
        );
        expect(checkbox.value, true);
        expect(
          Directionality.of(tester.element(find.byType(CheckboxListTile).last)),
          config.$2 == 'ar' ? TextDirection.rtl : TextDirection.ltr,
        );
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}
