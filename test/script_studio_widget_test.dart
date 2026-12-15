import 'support/arb_catalog.dart';

import 'support/async_test_driver.dart';

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/script_studio/domain/sessions/studio_cubit.dart';
import 'package:mbsketch/features/script_studio/domain/studio_document.dart';
import 'package:mbsketch/features/script_studio/presentation/studio/studio_dialog.dart';

import 'script_studio_test.dart';

Future<void> settleStudio(WidgetTester tester) async {
  await tester.pump();
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 80)),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final lang in ['en', 'ar']) {
    testWidgets(
      'studio recovers, previews, approves and returns editable scenes in $lang',
      (tester) async {
        tester.view.physicalSize = lang == 'ar'
            ? const Size(480, 800)
            : const Size(1000, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final a = sampleAsset();
        final scene = StudioScene(
          title: 'Cloud',
          narration: 'Backup',
          visual: 'Cloud storage',
          elements: [StudioElement.fromJson(elementJson(assetId: a.id))],
        );
        final repo = MemoryStudioRepository()
          ..draft = StudioDocument(
            script: 'Backup',
            inputScript: 'Backup',
            scenes: [scene],
            assets: {a.id: a},
          );
        final art = ArtworkStore();
        final c = StudioCubit(
          repository: repo,
          ai: FakeStudioAi(),
          projectId: 'p',
          size: const Size(960, 540),
          artworks: art,
        );
        addTearDown(() async {
          await disposeWidgetFixture(tester, () async {
            if (!c.isClosed) await c.close();
            await art.dispose();
          });
        });
        await tester.runAsync(() => art.load(Graphic(svg: a.svg)));
        List<Scene>? result;
        String tr(String s) => lang == 'ar' ? arbArabicStrings[s]! : s;
        if (const bool.fromEnvironment('STUDIO_CAPTURE')) {
          await tester.runAsync(() async {
            final font = FontLoader('StudioTestFont')
              ..addFont(rootBundle.load('assets/fonts/Tajawal-Regular.ttf'));
            await font.load();
          });
        }
        final captureKey = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: captureKey,
            child: MaterialApp(
              locale: Locale(lang),
              supportedLocales: const [Locale('en'), Locale('ar')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              theme: ThemeData(
                fontFamily: const bool.fromEnvironment('STUDIO_CAPTURE')
                    ? 'StudioTestFont'
                    : null,
                brightness: lang == 'ar' ? Brightness.dark : Brightness.light,
              ),
              home: Builder(
                builder: (context) => Scaffold(
                  body: TextButton(
                    onPressed: () async {
                      result = await showDialog<List<Scene>>(
                        context: context,
                        builder: (_) => StudioDialog(
                          cubit: c,
                          settings: const ProjectSettings(),
                          artworks: art,
                        ),
                      );
                    },
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await settleStudio(tester);
        expect(find.byKey(const ValueKey('studio-title-font')), findsOneWidget);
        expect(find.byKey(const ValueKey('studio-body-font')), findsOneWidget);
        await tester.ensureVisible(
          find.byKey(const ValueKey('studio-title-font')),
        );
        await tester.tap(find.byKey(const ValueKey('studio-title-font')));
        for (
          var i = 0;
          i < 30 && find.text(tr('Font family')).evaluate().isEmpty;
          i++
        ) {
          await settleStudio(tester);
        }
        expect(find.text(tr('Font family')), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Noto Sans Arabic'),
          80,
          scrollable: find
              .descendant(
                of: find.byType(ListView).last,
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await Scrollable.ensureVisible(
          tester.element(find.text('Noto Sans Arabic')),
          alignment: .5,
        );
        await settleStudio(tester);
        await tester.tap(find.text('Noto Sans Arabic'));
        await settleStudio(tester);
        expect(c.state.document.design.titleFont.name, 'Noto Sans Arabic');
        final mode = find.byKey(const ValueKey('studio-title-language-mode'));
        await tester.ensureVisible(mode);
        await settleStudio(tester);
        await tester.tap(mode);
        await tester.pumpAndSettle();
        await tester.tap(
          find.text(tr('Separate Arabic and English fonts')).last,
        );
        await settleStudio(tester);
        expect(
          find.byKey(const ValueKey('studio-title-arabic-font')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('studio-title-english-font')),
          findsOneWidget,
        );
        expect(c.state.document.design.titleLanguages.enabled, true);
        expect(c.state.document.design.bodyLanguages.enabled, false);
        final englishChoice = find.byKey(
          const ValueKey('studio-title-english-font'),
        );
        await Scrollable.ensureVisible(
          tester.element(englishChoice),
          alignment: .5,
        );
        await settleStudio(tester);
        await tester.tap(englishChoice);
        for (
          var i = 0;
          i < 30 && find.text(tr('Font family')).evaluate().isEmpty;
          i++
        ) {
          await settleStudio(tester);
        }
        await tester.scrollUntilVisible(
          find.text('Noto Sans'),
          80,
          scrollable: find
              .descendant(
                of: find.byType(ListView).last,
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await Scrollable.ensureVisible(
          tester.element(find.text('Noto Sans')),
          alignment: .5,
        );
        await settleStudio(tester);
        await tester.tap(find.text('Noto Sans'));
        await settleStudio(tester);
        expect(repo.draft!.design.titleLanguages.english.name, 'Noto Sans');
        expect(repo.draft!.design.titleLanguages.arabic.automatic, true);

        await tester.ensureVisible(mode);
        await settleStudio(tester);
        await tester.tap(mode);
        await tester.pumpAndSettle();
        await tester.tap(find.text(tr('One font for both languages')).last);
        await settleStudio(tester);
        expect(c.state.document.design.titleFont.name, 'Noto Sans Arabic');
        expect(repo.draft!.design.titleLanguages.enabled, false);
        await tester.ensureVisible(mode);
        await settleStudio(tester);
        await tester.tap(mode);
        await tester.pumpAndSettle();
        await tester.tap(
          find.text(tr('Separate Arabic and English fonts')).last,
        );
        await settleStudio(tester);
        await Scrollable.ensureVisible(
          tester.element(find.byKey(const ValueKey('studio-style'))),
          alignment: .5,
        );
        await settleStudio(tester);
        await tester.tap(find.byKey(const ValueKey('studio-style')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(tr('Colored sketchnote')).last);
        await settleStudio(tester);
        expect(c.state.document.design.style, sketchStudioStyle);
        expect(c.state.document.drawingStyle, classicStudioStyle);
        expect(repo.draft!.design.style, sketchStudioStyle);
        await tester.drag(find.byType(ListView).last, const Offset(0, 1000));
        await settleStudio(tester);
        if (const bool.fromEnvironment('STUDIO_CAPTURE')) {
          await tester.runAsync(() async {
            final boundary =
                captureKey.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final image = await boundary.toImage();
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            await File('/tmp/mbsketch-studio-design-$lang.png')
                .writeAsBytes(data!.buffer.asUint8List());
            image.dispose();
          });
        }
        await tester.scrollUntilVisible(
          find.byWidgetPredicate(
            (widget) =>
                widget is TextField &&
                widget.decoration?.labelText == tr('Video script'),
          ),
          100,
          scrollable: find
              .descendant(
                of: find.byType(ListView).last,
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await settleStudio(tester);
        expect(find.text('Backup'), findsOneWidget);
        expect(find.textContaining('artist@example.com'), findsOneWidget);
        expect(find.byKey(const ValueKey('studio-model')), findsOneWidget);
        expect(find.byKey(const ValueKey('studio-effort')), findsOneWidget);
        expect(find.text(tr('Sign out')), findsOneWidget);
        await tester.ensureVisible(find.byKey(const ValueKey('studio-effort')));
        await settleStudio(tester);
        await tester.tap(find.byKey(const ValueKey('studio-effort')));
        await tester.pumpAndSettle();
        await tester.tap(
          find
              .text(lang == 'ar' ? arbArabicStrings['effort.high']! : 'high')
              .last,
        );
        await tester.pumpAndSettle();
        expect(c.state.effort, 'high');
        final input = find.byType(TextField).first;
        await tester.ensureVisible(input);
        await settleStudio(tester);
        await tester.tap(input);
        await tester.enterText(input, 'Backup revised input');
        await tester.pump(const Duration(milliseconds: 800));
        await settleStudio(tester);
        expect(tester.widget<TextField>(input).enabled, isTrue);
        expect(repo.draft!.inputScript, 'Backup revised input');
        await tester.tap(find.text(tr('Scenes and preview')));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await settleStudio(tester);
        expect(find.byType(CustomPaint), findsWidgets);
        final layoutChoice = find.byKey(const ValueKey('studio-scene-layout'));
        await Scrollable.ensureVisible(
          tester.element(layoutChoice),
          alignment: .5,
        );
        await settleStudio(tester);
        await tester.tap(layoutChoice);
        await tester.pumpAndSettle();
        await tester.tap(find.text(tr('Central idea and branches')).last);
        await settleStudio(tester);
        expect(repo.draft!.scenes.single.layout, 'hub');
        expect(c.state.scene!.id, isNot(scene.id));
        final currentSceneId = c.state.scene!.id;

        if (const bool.fromEnvironment('STUDIO_CAPTURE')) {
          await tester.runAsync(() async {
            final boundary =
                captureKey.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary;
            final image = await boundary.toImage();
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            await File('/tmp/mbsketch-studio-$lang.png')
                .writeAsBytes(data!.buffer.asUint8List());
            image.dispose();
          });
        }
        final approve = find.text(tr('Approve scene and save drawings'));
        await tester.scrollUntilVisible(
          approve,
          150,
          scrollable: find
              .descendant(
                of: find.byType(ListView).last,
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await Scrollable.ensureVisible(tester.element(approve), alignment: 0.5);
        await settleStudio(tester);
        await tester.tap(approve);
        await settleStudio(tester);
        expect(repo.approved.single.id, a.id);
        expect(c.state.document.approved, {currentSceneId});
        await tester.tap(find.text(tr('Approved library')));
        await settleStudio(tester);
        expect(
          find.text(lang == 'ar' ? 'تخزين سحابي' : 'Cloud storage'),
          findsOneWidget,
        );
        await tester.tap(find.text(tr('Add approved scenes to project')));
        await settleStudio(tester);
        expect(result!.single.graphics.single.svg, a.svg);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        // Dispose spans stream callbacks and completed draft writes in the fake
        // clock; pump both zones while awaiting the real lifecycle completion.
        var closed = false;
        final closing = c.close().then((_) {
          closed = true;
        });
        for (var i = 0; i < 20 && !closed; i++) {
          await settleStudio(tester);
        }
        expect(closed, isTrue);
        await closing;
      },
    );
  }
}
