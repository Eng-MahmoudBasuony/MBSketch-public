import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' show TextSelection;
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/letter_strokes.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/text_editing/presentation/text_editor/formatted_text_controller.dart';

import 'helpers/initialize_shaping.dart';

const red = 0xffc23838, teal = 0xff087e83;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initializeShaping);
  test('legacy run JSON stays identical; optional colour round-trips', () {
    const old = TextFormatRun(start: 1, length: 2, bold: true);
    expect(old.toJson().containsKey('FlutterColor'), false);
    expect(
      TextFormatRun.fromJson({...old.toJson(), 'Color': 'legacy extension'})
          .color,
      isNull,
    );
    final run = TextFormatRun.fromJson({...old.toJson(), 'FlutterColor': teal});
    expect(run.color, teal);
    expect(TextFormatRun.fromJson(run.toJson()).toJson(), run.toJson());
    for (final invalid in [-1, 0x100000000, 1.5, 'red', double.nan]) {
      expect(
        () =>
            TextFormatRun.fromJson({...old.toJson(), 'FlutterColor': invalid}),
        throwsFormatException,
      );
    }
  });
  test('editing and emphasis retain unaffected document ink', () {
    final controller = FormattedTextController(
      Graphic(
        text: 'ABCDE',
        formatRuns: const [TextFormatRun(start: 1, length: 3, color: teal)],
      ),
    );
    addTearDown(controller.dispose);
    controller.selection = const TextSelection(baseOffset: 2, extentOffset: 3);
    controller.apply('bold', true);
    var runs = resolveTextRuns(controller.text, controller.runs);
    expect(runs.firstWhere((r) => r.start == 2).color, teal);
    controller.text = 'ABxCDE';
    runs = resolveTextRuns(controller.text, controller.runs);
    expect(
      runs
          .where((r) => r.start > 0 && r.start < 5)
          .every((r) => r.color == teal),
      true,
    );
    final clear = resolveTextRuns('ABC', const [
      TextFormatRun(start: 0, length: 3, color: red),
      TextFormatRun(start: 1, length: 1),
    ]);
    expect(clear.map((r) => r.color), [red, null, red]);
  });
  for (final value in ['Flutter office', 'بَيْت قلم', 'Flutter بيت']) {
    test(
      'styled writing follows the underline and retains ink: $value',
      () async {
        final store = ArtworkStore();
        addTearDown(store.dispose);
        final end = value.indexOf(' ');
        final g = Graphic(
          text: value,
          fontSize: 60,
          sourceJson: const {writingKey: automaticGuide},
          formatRuns: [
            TextFormatRun(
              start: 0,
              length: end,
              color: red,
              bold: true,
              italic: true,
              underline: true,
            ),
            TextFormatRun(
              start: end + 1,
              length: value.length - end - 1,
              color: teal,
            ),
          ],
        );
        final art = await store.load(Graphic.fromJson(g.toJson()));
        final plain = await store.load(g.copyWith(sourceJson: {}));
        expect(plain.writing, isNull);
        expect(art.size, plain.size);
        expect(art.strokeLength, plain.strokeLength);
        final motion = art.writing!;
        final a = motion.at(.98), b = motion.at(1);
        expect(b.dy, closeTo(a.dy, .01));
        expect(
          b.dx,
          value.startsWith('ب') ? lessThan(a.dx) : greaterThan(a.dx),
        );
        final recorder = ui.PictureRecorder();
        motion.at(.98, ui.Canvas(recorder), const ui.Color(0xff000000));
        final pic = recorder.endRecording();
        final img = await pic.toImage(
          art.size.width.ceil(),
          art.size.height.ceil(),
        );
        final data = (await img.toByteData())!;
        int count(int rgb) {
          int result = 0;
          for (var i = 0; i < data.lengthInBytes; i += 4) {
            if (data.getUint32(i) == ((rgb & 0xffffff) << 8 | 255)) result++;
          }
          return result;
        }

        expect(count(red), greaterThan(50));
        expect(count(teal), greaterThan(50));
        expect(count(0xff000000), 0);
        img.dispose();
        pic.dispose();
      },
    );
  }
  for (final text in ['سلام', 'لا', 'السَّلَام', 'office', 'AVATAR']) {
    test(
      'colour inside $text never splits joining, ligatures or kerning',
      () async {
        final store = ArtworkStore();
        addTearDown(store.dispose);
        final plain = Graphic(text: text, fontSize: 40);
        final colored = plain.copyWith(
          formatRuns: [const TextFormatRun(start: 1, length: 1, color: red)],
        );
        final a = await store.load(plain), b = await store.load(colored);
        expect(b.size, a.size);
        expect(b.strokeLengths, a.strokeLengths);
        expect(
          b.paths.map((p) => p.getBounds()),
          a.paths.map((p) => p.getBounds()),
        );
        expect(b.length, a.length);
        expect(b.strokeColors.length, b.metrics.length);
      },
    );
  }
  for (final guided in [false, true]) {
    for (final text in ['MMMM NNNN', 'سلام عالم', 'Code كود']) {
      test(
        'coloured $text (guided=$guided) retains geometry, pen ink and preview/export parity',
        () async {
          final store = ArtworkStore();
          addTearDown(store.dispose);
          final boundary = text.indexOf(' ');
          final plain = Graphic(
            text: text,
            sourceJson: guided ? const {writingKey: automaticGuide} : const {},
            fontSize: 40,
            width: 600,
            height: 120,
            formatRuns: [TextFormatRun(start: 0, length: boundary)],
            duration: 4,
          );
          final colored = plain.copyWith(
            formatRuns: [
              TextFormatRun(start: 0, length: boundary, color: red),
              TextFormatRun(
                start: boundary,
                length: text.length - boundary,
                color: teal,
              ),
            ],
          );
          // Colour alone must match whole-text shaping, including kerning across
          // colour boundaries; legacy emphasis boundaries retain their old path.
          final uncolored = colored.copyWith(formatRuns: []);
          final a = await store.load(uncolored), b = await store.load(colored);
          expect(a.size, b.size);
          expect(a.strokeLengths, b.strokeLengths);
          expect(
            a.paths.map((p) => p.getBounds()),
            b.paths.map((p) => p.getBounds()),
          );
          expect(b.strokeColors.length, b.metrics.length);
          expect(b.strokeColors.toSet(), {red, teal});
          expect(b.writing != null, guided);
          expect(await store.load(Graphic.fromJson(colored.toJson())), same(b));
          final plan = await ProjectPlan.build(
            DoodleProject(
              scenes: [
                Scene(graphics: [colored]),
              ],
            ),
            store,
          );
          Future<Uint8List> pixels(double time, bool preview) async {
            final recorder = ui.PictureRecorder();
            DoodleRenderer(store).paintProject(
              ui.Canvas(recorder),
              const ui.Size(960, 540),
              plan,
              time,
              hideHand: true,
              usePreviewCache: preview,
            );
            final picture = recorder.endRecording();
            final image = await picture.toImage(960, 540);
            try {
              return (await image.toByteData())!.buffer.asUint8List();
            } finally {
              image.dispose();
              picture.dispose();
            }
          }

          int matching(Uint8List bytes, int color) {
            var count = 0;
            for (var i = 0; i < bytes.length; i += 4) {
              if ((bytes[i] - ((color >> 16) & 255)).abs() < 15 &&
                  (bytes[i + 1] - ((color >> 8) & 255)).abs() < 15 &&
                  (bytes[i + 2] - (color & 255)).abs() < 15) {
                count++;
              }
            }
            return count;
          }

          final early = await pixels(3.8, true),
              finalFrame = await pixels(plan.duration, true);
          expect(early, await pixels(3.8, false));
          expect(finalFrame, await pixels(plan.duration, false));
          expect(matching(early, red), greaterThan(0));
          expect(matching(early, teal), greaterThan(0));
          expect(matching(finalFrame, red), greaterThan(10));
          expect(matching(finalFrame, teal), greaterThan(10));
        },
      );
    }
  }
}
