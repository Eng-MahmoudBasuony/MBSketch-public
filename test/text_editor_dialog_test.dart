import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/design_system/presentation/widgets/preset_color_swatch.dart';
import 'package:mbsketch/features/text_editing/presentation/text_editor/text_editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/text_editing/presentation/text_editor/text_editor_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late TextPreview preview;
  setUpAll(() async {
    preview = await renderTextPreview(Graphic(text: 'Sample'));
  });
  testWidgets('palette applies to selected text and retains emphasis', (
    tester,
  ) async {
    Graphic? rendered;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TextEditorDialog(
            graphic: Graphic(
              text: 'بيت Flutter',
              formatRuns: const [
                TextFormatRun(start: 4, length: 7, bold: true),
              ],
            ),
            editing: true,
            pickFont: () async => null,
            previewLoader: (g) async {
              rendered = g;
              return preview;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final input = tester.widget<EditableText>(find.byType(EditableText).first);
    input.controller.selection = const TextSelection(
      baseOffset: 4,
      extentOffset: 11,
    );
    await tester.pumpAndSettle();
    final swatch = find.byType(PresetColorSwatch).at(2);
    await tester.ensureVisible(swatch);
    await tester.pumpAndSettle();
    await tester.tap(swatch);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 300));
    final runs = resolveTextRuns(rendered!.text!, rendered!.formatRuns);
    expect(runs.first.color, isNull);
    expect(runs.last.color, tester.widget<PresetColorSwatch>(swatch).color);
    expect(runs.last.bold, isTrue);
    expect(rendered!.color, 0xff000000);
    final style = find.text('Bold');
    await tester.ensureVisible(style);
    await tester.pumpAndSettle();
    await tester.tap(style);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bold Italic'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 300));
    final styled = resolveTextRuns(rendered!.text!, rendered!.formatRuns);
    expect(styled.first.italic, isFalse);
    expect(styled.last.bold && styled.last.italic, isTrue);
    expect(styled.last.color, runs.last.color);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'manual text edits retain language fonts until a replacement font is chosen',
    (tester) async {
      final original = Graphic(
        text: 'حزم Packages',
        languageFonts: const TextLanguageFonts(enabled: true),
      );
      Graphic? rendered;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TextEditorDialog(
              graphic: original,
              editing: true,
              pickFont: () async => null,
              previewLoader: (graphic) async {
                rendered = graphic;
                return preview;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Separate Arabic and English fonts'), findsOneWidget);
      await tester.enterText(
        find.byType(TextFormField).first,
        'حزم Packages 2',
      );
      await tester.pumpAndSettle();
      expect(rendered!.languageFonts.enabled, true);
      await tester.tap(find.text('Separate Arabic and English fonts'));
      await tester.pumpAndSettle();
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
      await tester.pumpAndSettle();
      await tester.tap(find.text('Noto Sans'));
      await tester.pumpAndSettle();
      expect(rendered!.languageFonts.enabled, false);
      expect(Graphic.fromJson(rendered!.toJson()).languageFonts.enabled, false);
      expect(original.languageFonts.enabled, true);
      await tester.pumpWidget(const SizedBox());
    },
  );
  for (final language in ['en', 'ar']) {
    testWidgets(
      '$language composer fits narrow screen and cancel preserves graphic',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final original = Graphic(text: 'Sample', x: 42, fontSize: 27.5);
        final before = original.toJson();
        Graphic? result;
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(language),
            supportedLocales: const [Locale('en'), Locale('ar')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () async {
                    result = await showDialog<Graphic>(
                      context: context,
                      builder: (_) => TextEditorDialog(
                        graphic: original,
                        editing: true,
                        pickFont: () async => null,
                        previewLoader: (_) async => preview,
                      ),
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(
          find.text(
            language == 'ar'
                ? 'عائلة الخط · Noto Sans'
                : 'Font family · Noto Sans',
          ),
          findsOneWidget,
        );
        await tester.enterText(
          find.byType(TextFormField).first,
          'Changed sample',
        );
        await tester.pumpAndSettle();
        expect(find.text('Changed sample'), findsOneWidget);
        expect(
          tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNotNull,
        );
        expect(tester.takeException(), isNull);
        await tester.tap(find.text(language == 'ar' ? 'إلغاء' : 'Cancel'));
        await tester.pumpAndSettle();
        expect(result, isNull);
        expect(original.toJson(), before);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}
