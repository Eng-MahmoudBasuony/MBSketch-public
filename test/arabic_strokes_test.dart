import 'dart:convert';
import 'dart:ui';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/letter_strokes.dart';
import 'package:mbsketch/core/rendering/text/shaped_text.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ArtworkStore store;
  setUp(() => store = ArtworkStore());
  tearDown(() => store.dispose());
  Graphic word(String value) => Graphic(
    text: value,
    font: 'Noto Sans Arabic',
    fontSize: 100,
    sourceJson: const {writingKey: arabicGuide},
  );
  test(
    'Arabic shaping preserves joins and source layout across cache and reopen',
    () async {
      final g = word('بيت قلم');
      final legacy = g.copyWith(sourceJson: {});
      final original = await store.load(legacy);
      final art = await store.load(g);
      expect(original.writing, isNull);
      expect(art.size, original.size);
      expect(art.strokeLength, original.strokeLength);
      expect(store.key(g), isNot(store.key(legacy)));
      final pen = art.writing!;
      expect(pen.at(0).dx, greaterThan(art.size.width * .85));
      expect(pen.at(.25).dx, greaterThan(pen.at(.8).dx));
      final copy = DoodleProject.decode(
        DoodleProject(
          scenes: [
            Scene(graphics: [g]),
          ],
        ).encode(),
      );
      expect(writingGuide(copy.scenes.first.graphics.first), arabicGuide);
      expect((await store.load(legacy)), same(original));
    },
  );
  Future<String> fontData(String name) async {
    final bytes = await rootBundle.load('assets/fonts/$name.ttf');
    return base64Encode(
      bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
    );
  }

  test('embedded Latin and split faces survive reopen without changing settled ink', () async {
    final tajawal = await fontData('Tajawal-Regular');
    final kalam = await fontData('Kalam-Bold');
    final latin = Graphic(
      text: 'flutter',
      font: 'Kalam',
      fontData: kalam,
      sourceJson: const {writingKey: latinGuide},
    );
    final mixed = word('بيت Flutter').copyWith(
      languageFonts: TextLanguageFonts(
        enabled: true,
        arabic: TextFontFace(name: 'Tajawal', data: tajawal),
        english: TextFontFace(name: 'Kalam', data: kalam),
      ),
    );
    final project = DoodleProject(
      scenes: [
        Scene(graphics: [latin, mixed]),
      ],
    );
    for (final g in DoodleProject.decode(
      project.encode(),
    ).scenes.single.graphics) {
      final plain = await store.load(g.copyWith(sourceJson: {}));
      final guided = await store.load(g);
      expect(plain.writing, isNull);
      expect(guided.size, plain.size);
      expect(guided.strokeLength, plain.strokeLength);
      for (var i = 0; i <= 100; i++) {
        expect(guided.writing!.at(i / 100).isFinite, isTrue);
      }
    }
    expect(
      writingGuide(
        mixed.copyWith(
          languageFonts: const TextLanguageFonts(
            enabled: true,
            arabic: TextFontFace(name: 'Missing'),
          ),
        ),
      ),
      isNull,
    );
  });

  for (final face in ['Noto Sans Arabic', 'Tajawal']) {
    test(
      '$face dots follow the bowl one at a time, right before left',
      () async {
        final art = await store.load(
          face == 'Tajawal'
              ? word('ت').copyWith(
                  font: face,
                  fontData: await fontData('Tajawal-Regular'),
                )
              : word('ت'),
        );
        final pen = art.writing!;
        final dots =
            art.metrics
                .map((m) => m.extractPath(0, m.length).getBounds())
                .where((r) => r.longestSide < 17)
                .map((r) => r.center)
                .toList()
              ..sort((a, b) => b.dx.compareTo(a.dx));
        expect(dots.length, 2);
        final w = art.size.width.ceil(), h = art.size.height.ceil();
        final stages = <int>{};
        for (var i = 0; i <= 80; i++) {
          final rec = PictureRecorder();
          pen.at(i / 80, Canvas(rec));
          final pic = rec.endRecording();
          final img = await pic.toImage(w, h);
          final rgba = (await img.toByteData())!;
          bool drawn(Offset p) =>
              rgba.getUint8((p.dy.floor() * w + p.dx.floor()) * 4 + 3) > 128;
          final right = drawn(dots.first), left = drawn(dots.last);
          expect(left && !right, isFalse);
          if (right) {
            expect(
              drawn(Offset(art.size.width / 2, art.size.height - 4)),
              isTrue,
            );
          }
          stages.add(
            left
                ? 2
                : right
                ? 1
                : 0,
          );
          img.dispose();
          pic.dispose();
        }
        expect(stages, containsAll([0, 1, 2]));
      },
    );
  }
  test('Arabic body precedes its fatha, including after seeking', () async {
    final g = word('لَ');
    final art = await store.load(g);
    final motion = art.writing!;
    final marks = <Path>[];
    final shaped = await shapeArabicText(
      g,
      onGlyph: (cluster, path, mark) {
        if (mark) marks.add(path);
      },
    );
    final mark = marks.single
        .shift(-shaped!.$1.getBounds().topLeft)
        .getBounds();
    expect(motion.at(0).dy, greaterThan(mark.bottom));
    expect(mark.inflate(1).contains(motion.at(1)), isTrue);
    final start = motion.at(.1);
    motion.at(.95);
    expect(motion.at(.1), start);
  });
  test(
    'embedded Latin stems proceed left to right between RTL words',
    () async {
      final g = word('ا ll ا')
          .copyWith(languageFonts: const TextLanguageFonts(enabled: true));
      final art = await store.load(g);
      final pen = art.writing!;
      final stems = <Path>[];
      final shaped = await shapeArabicText(
        g,
        onGlyph: (cluster, path, mark) {
          if (!path.getBounds().isEmpty) stems.add(path);
        },
      );
      final positions = stems
          .map((p) => p.getBounds().center.dx - shaped!.$1.getBounds().left)
          .toList();
      expect(positions, hasLength(4));
      expect(positions.first, greaterThan(positions[2]));
      expect(positions[1], lessThan(positions[2]));
      expect(positions.last, lessThan(positions[1]));
      final contacts = <int>[];
      for (int i = 0; i <= 500; i++) {
        final tip = pen.at(i / 500);
        final j = positions.indexWhere((x) => (tip.dx - x).abs() < 1);
        if (j >= 0 && tip.dy > 25 && tip.dy < 45 && contacts.lastOrNull != j) {
          contacts.add(j);
        }
      }
      expect(contacts, [0, 1, 2, 3]);
    },
  );
  test('mixed titles and stacked marks keep the original layout and ink after reopening', () async {
    for (final text in [
      'إزّاي Flutter بيقرأ ملفّ pubspec.yaml؟',
      'Pub بيحفظ الحِزَم النّاقصة',
      'مُحَمَّدٌ',
      'قَلْبٍ',
      'مُدَرِّسًا',
    ]) {
      final g = word(text)
          .copyWith(languageFonts: const TextLanguageFonts(enabled: true));
      final copy = DoodleProject.decode(
        DoodleProject(
          scenes: [
            Scene(graphics: [g]),
          ],
        ).encode(),
      ).scenes.first.graphics.first;
      final guided = await store.load(copy);
      final plain = await store.load(g.copyWith(sourceJson: {}));
      expect(guided.writing, isNotNull, reason: text);
      expect(guided.size, plain.size);
      expect(guided.strokeLength, plain.strokeLength);
      expect(plain.writing, isNull);
    }
  });
  test('unsupported formatting stays on the original text path', () {
    for (final g in [
      word('أهلا').copyWith(strike: true),
      word('مرحبا').copyWith(font: 'Custom'),
    ]) {
      expect(writingGuide(g), isNull);
    }
  });
}
