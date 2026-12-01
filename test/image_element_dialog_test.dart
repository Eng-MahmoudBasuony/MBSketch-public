import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/document/domain/image_element.dart';
import 'package:mbsketch/core/document/domain/raster_artwork.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/image_elements/application/image_import.dart';
import 'package:mbsketch/features/image_elements/presentation/image_editor/image_element_dialog.dart';

import 'image_elements_test.dart' show docsPng;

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
  for (final locale in ['en', 'ar']) {
    testWidgets('Crop applies once and Cancel preserves original in $locale', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(820, 850));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final store = ArtworkStore();

      final image = await tester.runAsync(
        () async =>
            ImageImport(store)
                .create('Docs.png', await docsPng(), const ui.Size(960, 540)),
      );
      Graphic? result;
      final boundary = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            locale: Locale(locale),
            supportedLocales: const [Locale('en'), Locale('ar')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: ThemeData(
              fontFamily: locale == 'ar' ? 'Tajawal' : 'Inter',
              brightness: locale == 'ar' ? Brightness.dark : Brightness.light,
            ),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () async {
                    result = await showDialog<Graphic>(
                      context: context,
                      builder: (_) =>
                          ImageElementDialog(graphic: image!, artworks: store),
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      Future<void> open() async {
        await tester.tap(find.text('Open'));
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pumpAndSettle();
      }

      await open();
      if (Platform.environment['IMAGE_ELEMENT_EVIDENCE'] == '1') {
        await tester.runAsync(() async {
          final rendered =
              await (boundary.currentContext!.findRenderObject()
                      as RenderRepaintBoundary)
                  .toImage();
          await Directory('artifacts/image-elements').create(recursive: true);
          await File('artifacts/image-elements/dialog-$locale.png')
              .writeAsBytes(
                (await rendered.toByteData(format: ui.ImageByteFormat.png))!
                    .buffer
                    .asUint8List(),
              );
          rendered.dispose();
        });
      }
      final preview = find.byKey(const ValueKey('image-crop-preview'));
      final rect = tester.getRect(preview);
      final gesture = await tester.startGesture(
        rect.topLeft + Offset(rect.width * .2, rect.height * .2),
      );
      await gesture.moveTo(
        rect.topLeft + Offset(rect.width * .8, rect.height * .8),
      );
      await gesture.up();
      await tester.pump();
      final appearance = find.byType(DropdownButtonFormField<String>);
      await tester.ensureVisible(appearance);
      await tester.tap(appearance);
      await tester.pumpAndSettle();
      final fade = find.text(locale == 'ar' ? 'ظهور تدريجي' : 'Fade In').last;
      await tester.ensureVisible(fade);
      await tester.tap(fade);
      await tester.pump();
      await tester.tap(find.text(locale == 'ar' ? 'تطبيق' : 'Apply'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(result, isNotNull);
      expect(ImageElement.of(result!)!.fadeIn, isTrue);
      expect(rasterCrop(rasterArtwork(result!)!).width, closeTo(.6, .02));
      expect(
        rasterBytes(rasterArtwork(result!)!),
        rasterBytes(rasterArtwork(image!)!),
      );
      expect(
        rasterCrop(rasterArtwork(image)!),
        const Rect.fromLTWH(0, 0, 1, 1),
      );
      result = null;
      await open();
      await tester.tap(find.text(locale == 'ar' ? 'إلغاء' : 'Cancel'));
      await tester.pumpAndSettle();
      expect(result, isNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      var disposed = false;
      store.dispose().then((_) => disposed = true);
      for (var i = 0; i < 20 && !disposed; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      expect(disposed, isTrue);
    });
  }
}
