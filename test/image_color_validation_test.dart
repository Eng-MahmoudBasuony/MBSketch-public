import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/image_element.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/document/domain/raster_artwork.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/image_elements/presentation/image_editor/image_element_dialog.dart';
import 'package:mbsketch/l10n/app_strings.dart';

ui.Picture _emptyPicture() {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder);
  return recorder.endRecording();
}

// Image decoding is not under test: supply a prepared immutable artwork at
// the existing store boundary, while exercising the actual dialog and Apply.
class _PreparedArtwork extends ArtworkStore {
  _PreparedArtwork()
    : artwork = Artwork(
        _emptyPicture(),
        const ui.Size(200, 100),
        const [],
        const [],
        isRaster: true,
      );
  final Artwork artwork;
  final loads = <Graphic>[];
  @override
  Future<Artwork> load(Graphic graphic) async {
    loads.add(graphic);
    return artwork;
  }

  @override
  Future<void> dispose() async {
    artwork.dispose();
    await super.dispose();
  }
}

void main() {
  for (final language in ['en', 'ar']) {
    testWidgets(
      'invalid image HEX blocks Apply and valid RGB/ARGB saves in $language',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1100, 1400));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final store = _PreparedArtwork();
        final original = Graphic(
          id: 'owned-image',
          width: 200,
          height: 100,
          sourceJson: freezeSource({
            rasterArtworkKey: {'bytes': 'original-bytes'},
            imageElementKey: const ImageElement(borderWidth: 2).toJson(),
          }),
        );
        final before = original.toJson();
        Graphic? saved;
        String tr(String key) =>
            language == 'ar' ? arabicStrings[key] ?? key : key;
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(language),
            supportedLocales: const [Locale('en'), Locale('ar')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () async {
                    saved = await showDialog<Graphic>(
                      context: context,
                      builder: (_) => ImageElementDialog(
                        graphic: original,
                        artworks: store,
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
        final field = find.byKey(const ValueKey('image-color-borderColor'));
        await tester.ensureVisible(field);
        await tester.pumpAndSettle();
        for (final raw in [
          '',
          '#12',
          '#ZZZZZZ',
          '#1234567',
          '##123456',
          '-12345',
        ]) {
          await tester.enterText(field, raw);
          await tester.pumpAndSettle();
          expect(
            tester
                .widget<FilledButton>(
                  find.widgetWithText(FilledButton, tr('Apply')),
                )
                .onPressed,
            isNull,
          );
          expect(
            find.text(tr('Enter six or eight HEX digits.')),
            findsOneWidget,
          );
          expect(original.toJson(), before);
          expect(saved, isNull);
        }
        await tester.enterText(field, ' #12aB34 ');
        await tester.pumpAndSettle();
        expect(find.text(tr('Enter six or eight HEX digits.')), findsNothing);
        expect(
          tester
              .widget<FilledButton>(
                find.widgetWithText(FilledButton, tr('Apply')),
              )
              .onPressed,
          isNotNull,
        );
        await tester.tap(find.widgetWithText(FilledButton, tr('Apply')));
        await tester.pumpAndSettle();
        expect(ImageElement.of(saved!)!.borderColor, 0xff12ab34);
        expect(original.toJson(), before);
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(field);
        await tester.pumpAndSettle();
        await tester.enterText(field, '#80123456');
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, tr('Apply')));
        await tester.pumpAndSettle();
        expect(ImageElement.of(saved!)!.borderColor, 0x80123456);
        expect(saved!.id, original.id);
        expect(rasterArtwork(saved!)!['bytes'], 'original-bytes');
        expect(original.toJson(), before);
        await tester.pumpWidget(const SizedBox());
        await store.dispose();
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'disabled background drops only its invalid buffer; Cancel never applies',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1100, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final store = _PreparedArtwork();
      final original = Graphic(
        sourceJson: freezeSource({
          rasterArtworkKey: {'bytes': 'source'},
          imageElementKey: const ImageElement(backgroundColor: 0xffffffff)
              .toJson(),
        }),
      );
      final before = original.toJson();
      Graphic? saved;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  saved = await showDialog<Graphic>(
                    context: context,
                    builder: (_) =>
                        ImageElementDialog(graphic: original, artworks: store),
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
      final bg = find.byKey(const ValueKey('image-color-backgroundColor'));
      await tester.ensureVisible(bg);
      await tester.pumpAndSettle();
      await tester.enterText(bg, '#broken');
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Apply'))
            .onPressed,
        isNull,
      );
      final border = find.byKey(const ValueKey('image-color-borderColor'));
      await tester.ensureVisible(border);
      await tester.pumpAndSettle();
      await tester.enterText(border, '#invalid');
      await tester.pumpAndSettle();
      final toggle = find.widgetWithText(SwitchListTile, 'Image background');
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(bg, findsNothing);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Apply'))
            .onPressed,
        isNull,
        reason: 'Disabling background must not clear the invalid frame buffer',
      );
      await tester.ensureVisible(border);
      await tester.pumpAndSettle();
      await tester.enterText(border, '#123456');
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Apply'))
            .onPressed,
        isNotNull,
      );
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(bg, findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Apply'))
            .onPressed,
        isNotNull,
      );
      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await tester.pumpAndSettle();
      expect(saved, isNull);
      expect(original.toJson(), before);
      await tester.pumpWidget(const SizedBox());
      await store.dispose();
      expect(tester.takeException(), isNull);
    },
  );
}
