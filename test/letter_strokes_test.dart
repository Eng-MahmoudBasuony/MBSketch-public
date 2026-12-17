import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/letter_strokes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ArtworkStore store;
  setUp(() => store = ArtworkStore());
  tearDown(() => store.dispose());
  Graphic text(String value) => Graphic(
    text: value,
    fontSize: 80,
    sourceJson: const {writingKey: latinGuide},
  );
  test('writing uses font ink, preserves settled geometry and isolates cached legacy text', () async {
    final guided = text('flutter pub get');
    final legacy = guided.copyWith(sourceJson: {});
    expect(store.key(legacy), isNot(store.key(guided)));
    final a = await store.load(legacy), b = await store.load(guided);
    expect(a.writing, isNull);
    expect(b.writing, isNotNull);
    expect(b.size, a.size);
    expect(b.strokeLength, a.strokeLength);
    expect((await store.load(legacy)), same(a));
    expect(b.writing!.at(.3), b.writing!.at(.3));
  });
  test(
    'one vertical pen stroke reveals a filled stem starting at the top',
    () async {
      final artwork = await store.load(text('ll'));
      final recorder = PictureRecorder();
      final tip = artwork.writing!.at(
        .18,
        Canvas(recorder),
        const Color(0xff087f84),
      );
      final picture = recorder.endRecording();
      final image = await picture.toImage(100, 100);
      final pixels = (await image.toByteData())!;
      int ink(int x, int y) => pixels.getUint32((y * 100 + x) * 4);
      expect(tip.dx, lessThan(artwork.size.width / 2));
      expect(tip.dy, inExclusiveRange(5, artwork.size.height - 10));
      expect(ink(tip.dx.floor(), tip.dy.floor()), 0x087f84ff);
      expect(ink(tip.dx.floor(), tip.dy.floor() + 10), 0);
      expect(ink((artwork.size.width - tip.dx).floor(), 3), 0);
      image.dispose();
      picture.dispose();
    },
  );
  test(
    'guide never substitutes unsupported letters, fonts, or formatting',
    () async {
      for (final g in [
        text('العربية'),
        text('a1'),
        text('a').copyWith(italic: true),
        text('l').copyWith(underline: true),
        text('hi').copyWith(font: 'Other'),
      ]) {
        expect(usesLetterStrokes(g), false);
      }
      for (final bold in [false, true]) {
        final art = await store.load(
          text('ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz.')
              .copyWith(bold: bold),
        );
        expect(art.writing, isNotNull);
        for (int i = 0; i <= 100; i++) {
          expect(art.writing!.at(i / 100).isFinite, isTrue);
        }
      }
    },
  );
}
