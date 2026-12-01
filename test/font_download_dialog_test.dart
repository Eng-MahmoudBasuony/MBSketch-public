import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/text_editing/data/downloadable_fonts.dart';
import 'package:mbsketch/features/text_editing/presentation/font_download/download_fonts_dialog.dart';

class TestFonts extends DownloadableFonts {
  final bytes = Uint8List.fromList([1, 2, 3]);
  @override
  Future<List<DownloadableFont>> catalog() async => [
    const DownloadableFont(
      'sample',
      'Sample Arabic',
      'https://example.com/font',
      '',
    ),
  ];
  @override
  Future<Uint8List?> cached(DownloadableFont font) async => null;
  @override
  Future<Uint8List> obtain(DownloadableFont font) async => bytes;
}

void main() {
  testWidgets(
    'Arabic download picker fits narrow screens and returns selected font',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      (String, Uint8List)? selected;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  selected = await showDialog<(String, Uint8List)>(
                    context: context,
                    builder: (_) =>
                        DownloadFontsDialog(repository: TestFonts()),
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
      expect(find.text('تحميل خطوط عربية'), findsOneWidget);
      await tester.tap(find.text('Sample Arabic'));
      await tester.pumpAndSettle();
      expect(selected?.$1, 'Sample Arabic');
      expect(selected?.$2, [1, 2, 3]);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
