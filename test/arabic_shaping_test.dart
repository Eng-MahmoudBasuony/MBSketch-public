import 'dart:io';
import 'dart:convert';

import 'package:mbsketch/core/rendering/text/text_direction.dart';

import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/text_editing/presentation/text_editor/text_editor_cubit.dart';
import 'package:mbsketch/core/rendering/artwork.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('first strong direction ignores leading numbers and UI locale', () {
    expect(paragraphDirection('123 مرحبا'), ui.TextDirection.rtl);
    expect(paragraphDirection('١٢٣ Hello مرحبا'), ui.TextDirection.ltr);
  });
  test('invalid embedded font fails instead of yielding an empty successful preview', () async {
    final store = ArtworkStore();
    await expectLater(
      store.load(Graphic(text: 'مرحبا', fontData: base64Encode([1, 2, 3]))),
      throwsFormatException,
    );
    await store.dispose();
  });
  test('Arabic joins, ZWNJ and RTL stroke order are preserved', () async {
    final store = ArtworkStore();
    final joined = await store.load(Graphic(text: 'لا', fontSize: 64));
    final separated = await store.load(Graphic(text: 'ل\u200cا', fontSize: 64));
    expect(joined.size.width, lessThan(separated.size.width));
    final word = await store.load(Graphic(text: 'مرحبا', fontSize: 64));
    final contours = word.paths.single.computeMetrics().toList();
    final first = contours.first
        .extractPath(0, contours.first.length)
        .getBounds();
    expect(first.center.dx, greaterThan(word.size.width / 2));
    await store.dispose();
  });
  test(
    'bold Arabic changes actual outlines and formatting does not change text',
    () async {
      final store = ArtworkStore();
      final regular = Graphic(text: 'العربية', fontSize: 48);
      final bold = regular.copyWith(bold: true);
      final a = await store.load(regular), b = await store.load(bold);
      expect(a.length, isNot(closeTo(b.length, .01)));
      expect(regular.text, bold.text);
      expect(a.warnings, isEmpty);
      expect(b.warnings, isEmpty);
      await store.dispose();
    },
  );
  test(
    'Arabic joined vector outline is used by preview and export artwork',
    () async {
      final graphic = Graphic(
        text: 'السَّلَامُ عَلَيْكُمْ\nمرحبا MBSketch 123',
        fontSize: 64,
      );
      final store = ArtworkStore();
      final art = await store.load(graphic);
      expect(art.warnings, isEmpty);
      expect(art.paths, isNotEmpty);
      expect(art.length, greaterThan(100));
      final preview = await renderTextPreview(graphic);
      expect(preview.size, art.size);
      await File('artifacts/arabic-shaping-preview.png')
          .writeAsBytes(preview.png);
      final rec = ui.PictureRecorder();
      ui.Canvas(rec)
        ..drawColor(const ui.Color(0xffffffff), ui.BlendMode.src)
        ..translate(16, 16)
        ..drawPicture(art.picture);
      final pic = rec.endRecording();
      final img = await pic.toImage(
        art.size.width.ceil() + 32,
        art.size.height.ceil() + 32,
      );
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      await File('artifacts/arabic-shaping-white.png')
          .writeAsBytes(data!.buffer.asUint8List());
      img.dispose();
      pic.dispose();
      await store.dispose();
    },
  );
}
