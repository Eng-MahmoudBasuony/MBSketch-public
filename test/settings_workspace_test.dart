import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/design_system/presentation/layout/settings_workspace.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final font in ['Inter', 'Tajawal']) {
      await (FontLoader(
        font,
      )..addFont(rootBundle.load('assets/fonts/$font-Regular.ttf'))).load();
    }
  });
  for (final language in ['en', 'ar']) {
    for (final brightness in Brightness.values) {
      for (final layout in const [
        (Size(320, 540), 140.0),
        (Size(500, 540), 140.0),
        (Size(700, 520), 120.0),
        (Size(1400, 900), 0.0),
      ]) {
        for (final scale in [.8, 1.0, 2.0]) {
          testWidgets(
            'workspace retains controls $language $brightness ${layout.$1} scale=$scale',
            (tester) async {
              final size = layout.$1;
              tester.view.devicePixelRatio = 1;
              tester.view.physicalSize = size;
              addTearDown(tester.view.resetPhysicalSize);
              addTearDown(tester.view.resetDevicePixelRatio);
              var saved = 0, closed = 0, reset = 0;
              await tester.pumpWidget(
                MaterialApp(
                  locale: Locale(language),
                  supportedLocales: const [Locale('en'), Locale('ar')],
                  localizationsDelegates: GlobalMaterialLocalizations.delegates,
                  theme: ThemeData(
                    brightness: brightness,
                    fontFamily: language == 'ar' ? 'Tajawal' : 'Inter',
                  ),
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      textScaler: TextScaler.linear(scale),
                      viewInsets: EdgeInsets.only(bottom: layout.$2),
                    ),
                    child: child!,
                  ),
                  home: Scaffold(
                    body: SettingsWorkspace(
                      title: language == 'ar'
                          ? 'إعدادات المشروع والنصوص الطويلة'
                          : 'Project settings with a longer title',
                      subtitle: language == 'ar'
                          ? 'شرح طويل يساعد على فهم الإعدادات ومراجعتها قبل حفظ التغييرات.'
                          : 'A longer explanation helps review these settings before saving the changes.',
                      error: language == 'ar'
                          ? 'تعذّر حفظ الإعدادات. راجع القيم المطلوبة وحاول مرة أخرى.'
                          : 'The settings could not be saved. Review the required values and try again.',
                      body: ListView(
                        children: const [TextField(), Text('Body content')],
                      ),
                      onClose: () => closed++,
                      onSave: () => saved++,
                      onReset: () => reset++,
                    ),
                  ),
                ),
              );
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
              final save = find.byType(FilledButton);
              await tester.ensureVisible(save);
              await tester.tap(save);
              await tester.pump();
              expect(saved, 1);
              for (final control in [
                find.byType(OutlinedButton),
                find.byType(TextButton),
                find.byIcon(Icons.close),
              ]) {
                await tester.ensureVisible(control);
                await tester.tap(control);
                await tester.pump();
              }
              expect(closed, 2);
              expect(reset, 1);
              await tester.enterText(
                find.byType(TextField),
                language == 'ar' ? 'تعديل' : 'Edited',
              );
              await tester.pump();
              expect(tester.takeException(), isNull);
            },
          );
        }
      }
    }
  }
}
