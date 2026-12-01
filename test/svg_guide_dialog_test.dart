import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/l10n/app_strings.dart';
import 'package:mbsketch/features/image_elements/presentation/svg_guide/svg_guide_dialog.dart';

void main() {
  for (final language in ['en', 'ar']) {
    for (final brightness in Brightness.values) {
      testWidgets('guide scrolls and copies in $language $brightness', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(480, 700);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        String? copied;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              copied = (call.arguments as Map)['text'] as String;
            }
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          ),
        );
        String tr(String value) =>
            language == 'ar' ? arabicStrings[value]! : value;
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(language),
            supportedLocales: const [Locale('en'), Locale('ar')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: ThemeData(brightness: brightness),
            home: const Scaffold(body: SvgGuideButton()),
          ),
        );
        await tester.tap(find.byType(SvgGuideButton));
        await tester.pumpAndSettle();
        final context = tester.element(find.byType(SvgGuideDialog));
        expect(
          Directionality.of(context),
          language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
        );
        expect(find.text(tr('How colors appear')), findsOneWidget);
        await tester.tap(find.text(tr('Copy guide')));
        await tester.pumpAndSettle();
        expect(copied, svgGuideText(context));
        expect(copied, contains(tr(svgGuideColorNote)));
        await tester.tap(find.text(tr('Copy AI prompt')));
        await tester.pumpAndSettle();
        expect(copied, svgGuideText(context, forAi: true));
        expect(copied, startsWith(tr(svgGuidePromptIntro)));
        await tester.drag(
          find.byType(SingleChildScrollView).first,
          const Offset(0, -4000),
        );
        await tester.pumpAndSettle();
        expect(
          find.text(tr('Preview at the final size')).hitTestable(),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await tester.tap(find.text(tr('Close')));
        await tester.pumpAndSettle();
        expect(find.byType(SvgGuideDialog), findsNothing);
      });
    }
  }
}
