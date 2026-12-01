import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/project_settings/presentation/project_settings/widgets/video_settings_panel.dart';
import 'package:mbsketch/features/design_system/presentation/settings/settings_widgets.dart';

void main() {
  for (final ar in [false, true]) {
    testWidgets(
      'video settings validate custom dimensions and fit RTL/LTR $ar',
      (tester) async {
        await tester.runAsync(() async {
          await (FontLoader('MaterialIcons')
                ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')))
              .load();
          for (final name in ['Inter', 'Tajawal']) {
            await (FontLoader(name)
                  ..addFont(rootBundle.load('assets/fonts/$name-Regular.ttf')))
                .load();
          }
        });
        await tester.binding.setSurfaceSize(const Size(480, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final width = TextEditingController(text: '1920'),
            height = TextEditingController(text: '1080'),
            timecode = TextEditingController(text: '00:00:00:00');
        var settings = const ProjectSettings();
        final form = GlobalKey<FormState>(), capture = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(ar ? 'ar' : 'en'),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: ThemeData(
              fontFamily: 'Inter',
              fontFamilyFallback: const ['Tajawal'],
              colorScheme: ColorScheme.fromSeed(
                seedColor: Colors.indigo,
                brightness: ar ? Brightness.dark : Brightness.light,
              ),
            ),
            home: RepaintBoundary(
              key: capture,
              child: Scaffold(
                body: StatefulBuilder(
                  builder: (context, refresh) => SettingsDialog(
                    title: Text(ar ? 'إعدادات المشروع' : 'Project settings'),
                    content: Form(
                      key: form,
                      child: SingleChildScrollView(
                        child: VideoSettingsPanel(
                          settings: settings,
                          width: width,
                          height: height,
                          timecode: timecode,
                          onChanged: (v) => refresh(() => settings = v),
                        ),
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () {},
                        child: Text(ar ? 'إلغاء' : 'Cancel'),
                      ),
                      FilledButton(
                        onPressed: () {
                          form.currentState!.validate();
                        },
                        child: Text(ar ? 'تطبيق' : 'Apply'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.enterText(find.byType(TextFormField).first, '1919');
        expect(form.currentState!.validate(), false);
        expect(settings.outputSize.width, 1920);
        await tester.enterText(find.byType(TextFormField).first, '3840');
        await tester.enterText(find.byType(TextFormField).at(1), '2160');
        await tester.pumpAndSettle();
        expect(form.currentState!.validate(), true);
        expect(settings.size, const ProjectSettings().size);
        await tester.tap(find.text(ar ? 'المونتاج والصوت' : 'Editing & audio'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.runAsync(() async {
          final image =
              await (capture.currentContext!.findRenderObject()
                      as RenderRepaintBoundary)
                  .toImage();
          await Directory('artifacts').create(recursive: true);
          await File('artifacts/video-settings-${ar ? 'ar' : 'en'}.png')
              .writeAsBytes(
                (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer
                    .asUint8List(),
              );
          image.dispose();
        });
        await tester.pumpWidget(const SizedBox());
        width.dispose();
        height.dispose();
        timecode.dispose();
      },
    );
  }
}
