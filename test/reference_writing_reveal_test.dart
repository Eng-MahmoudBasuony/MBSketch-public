import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/local_trace_svg.dart';
import 'package:mbsketch/core/rendering/paint_reveal.dart';
import 'package:mbsketch/core/rendering/paint_writing.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final root = 'test/fixtures/reference_writing';
  PaintWritingLine line(
    Rect bounds,
    TextDirection direction,
    List<PaintWritingSpan> words,
  ) => PaintWritingLine(bounds, direction, words);

  test('multiline writing stays top-to-bottom and Arabic islands in LTR lines stay RTL', () {
    final contours = [
      for (final y in [10.0, 60.0])
        for (var i = 0; i < 4; i++) Rect.fromLTWH(10 + i * 20, y, 10, 20),
    ];
    final result = orderPaintWriting(contours, const Size(100, 100), [
      line(const Rect.fromLTWH(.1, .1, .7, .2), TextDirection.ltr, [
        const PaintWritingSpan(
          Rect.fromLTWH(.1, .1, .3, .2),
          TextDirection.ltr,
        ),
        const PaintWritingSpan(
          Rect.fromLTWH(.5, .1, .3, .2),
          TextDirection.rtl,
        ),
      ]),
      line(const Rect.fromLTWH(.1, .6, .7, .2), TextDirection.rtl, [
        const PaintWritingSpan(
          Rect.fromLTWH(.1, .6, .7, .2),
          TextDirection.rtl,
        ),
      ]),
    ]);
    expect(result.order, [0, 1, 3, 2, 7, 6, 5, 4]);
  });

  test('Latin filenames and decimal tokens keep weak-number LTR direction', () {
    final result = paintWritingFromRecognition([
      {
        'text': 'استخدم ../company_ui الإصدار 1.2.3',
        'confidence': .5,
        'rect': [0, 0, 1, 1],
        'words': [
          {
            'text': 'استخدم',
            'rect': [.8, 0, .2, 1],
          },
          {
            'text': '../company_ui',
            'rect': [.4, 0, .4, 1],
          },
          {
            'text': 'الإصدار',
            'rect': [.2, 0, .2, 1],
          },
          {
            'text': '1.2.3',
            'rect': [0, 0, .2, 1],
          },
        ],
      },
    ]);
    expect(result.single.spans.map((s) => s.direction), [
      TextDirection.rtl,
      TextDirection.ltr,
      TextDirection.rtl,
      TextDirection.ltr,
    ]);
  });

  test(
    'RTL permutes lettering once; pictures/frames and old ordering remain',
    () {
      final bounds = [
        const Rect.fromLTWH(0, 0, 100, 100),
        const Rect.fromLTWH(10, 40, 10, 20),
        const Rect.fromLTWH(40, 40, 10, 20),
        const Rect.fromLTWH(70, 40, 10, 20),
      ];
      final writing = [
        line(const Rect.fromLTWH(.1, .4, .7, .2), TextDirection.rtl, [
          const PaintWritingSpan(
            Rect.fromLTWH(.1, .4, .7, .2),
            TextDirection.rtl,
          ),
        ]),
      ];
      expect(orderPaintWriting(bounds, const Size(100, 100), const []).order, [
        0,
        1,
        2,
        3,
      ]);
      final result = orderPaintWriting(bounds, const Size(100, 100), writing);
      expect(result.order, [0, 3, 2, 1]);
      expect(result.order.toSet(), {0, 1, 2, 3});
      expect(result.rtl, {1, 2, 3});
    },
  );

  test('Arabic line keeps Latin and decimal/version islands left to right', () {
    final contours = [
      for (var i = 0; i < 8; i++) Rect.fromLTWH(5 + i * 11, 20, 6, 20),
    ];
    final result = orderPaintWriting(contours, const Size(100, 100), [
      line(const Rect.fromLTWH(0, .2, 1, .2), TextDirection.rtl, [
        const PaintWritingSpan(
          Rect.fromLTWH(0, .2, .23, .2),
          TextDirection.rtl,
        ),
        const PaintWritingSpan(
          Rect.fromLTWH(.25, .2, .43, .2),
          TextDirection.ltr,
        ),
        const PaintWritingSpan(
          Rect.fromLTWH(.7, .2, .29, .2),
          TextDirection.rtl,
        ),
      ]),
    ]);
    expect(result.order, [7, 6, 2, 3, 4, 5, 1, 0]);
    expect(result.rtl, {0, 1, 6, 7});
  });

  test(
    'closed Arabic contour starts at its right edge without changing length',
    () {
      final path = Path()..addRect(const Rect.fromLTWH(10, 10, 60, 30));
      final old = PaintReveal.samples([path], const Size(100, 100));
      final next = PaintReveal.samples(
        [path],
        const Size(100, 100),
        writing: [
          line(const Rect.fromLTWH(.1, .1, .6, .3), TextDirection.rtl, [
            const PaintWritingSpan(
              Rect.fromLTWH(.1, .1, .6, .3),
              TextDirection.rtl,
            ),
          ]),
        ],
      );
      expect((old['points'] as List<Offset>).first.dx, 10);
      expect((next['points'] as List<Offset>).first.dx, closeTo(70, 1));
      expect((next['seeds'] as List).length, (old['seeds'] as List).length);
    },
  );

  test('malformed/unsupported metadata is atomic legacy fallback', () {
    expect(readPaintWriting({'version': 2, 'lines': []}), isEmpty);
    expect(
      readPaintWriting({
        'version': 1,
        'lines': [
          {
            'bounds': [0, 0, 1, 1],
            'direction': 'rtl',
            'spans': [
              {
                'bounds': [0, 0, double.nan, 1],
                'direction': 'rtl',
              },
            ],
          },
        ],
      }),
      isEmpty,
    );
    expect(
      paintWritingFromRecognition([
        {
          'text': 'عربي',
          'confidence': .1,
          'rect': [0, 0, 1, 1],
          'words': [],
        },
      ]),
      isEmpty,
    );
  });

  test('reported real Arabic crop reveals from the right, retains final pixels and preview/export parity', () async {
    final source = await File('$root/arabic_subtitle.svg').readAsString();
    final recognition = jsonDecode(
      await File('$root/arabic_subtitle_recognition.json').readAsString(),
    );
    final writing = paintWritingFromRecognition(recognition);
    expect(writing, hasLength(1));
    expect(writing.single.direction, TextDirection.rtl);
    final corrected = withLocalTraceWriting(source, writing);
    expect(localTraceWriting(localTracePenSource(corrected)!), hasLength(1));
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final sameId = Graphic(
      id: 'writing-cache-fixture',
      svg: source,
      width: 458,
      height: 103,
    );
    final legacyArtwork = await store.load(sameId);
    final updatedArtwork = await store.load(sameId.copyWith(svg: corrected));
    expect(updatedArtwork, isNot(same(legacyArtwork)));
    expect(updatedArtwork.warnings, legacyArtwork.warnings);
    expect(
      updatedArtwork.contourReveal!.point(.2).dx,
      greaterThan(legacyArtwork.contourReveal!.point(.2).dx),
    );
    Future<Uint8List> render(String svg, double t, bool cache) async {
      final g = Graphic(svg: svg, width: 458, height: 103, duration: 1);
      final project = DoodleProject(
        settings: const ProjectSettings(showBrand: false, hand: 4),
        scenes: [
          Scene(graphics: [g]),
        ],
      );
      final plan = await ProjectPlan.build(project, store);
      final recorder = PictureRecorder();
      DoodleRenderer(store).paintScene(
        Canvas(recorder),
        project.settings,
        plan.segments.single.plan,
        t,
        showHand: false,
        usePreviewCache: cache,
      );
      final picture = recorder.endRecording(),
          image = await picture.toImage(458, 103);
      final result = (await image.toByteData(format: ImageByteFormat.rawRgba))!
          .buffer
          .asUint8List();
      image.dispose();
      picture.dispose();
      return result;
    }

    double inkX(Uint8List pixels) {
      var xSum = 0.0, count = 0;
      for (var y = 20; y < 90; y++) {
        for (var x = 25; x < 430; x++) {
          final i = (y * 458 + x) * 4;
          if (pixels[i] < 100 &&
              pixels[i + 1] < 100 &&
              pixels[i + 2] < 100 &&
              pixels[i + 3] > 200) {
            xSum += x;
            count++;
          }
        }
      }
      expect(count, greaterThan(100));
      return xSum / count;
    }

    final before = await render(source, .2, false),
        after = await render(corrected, .2, false);
    expect(inkX(before), lessThan(229));
    expect(inkX(after), greaterThan(229));
    expect(
      await render(corrected, 1, false),
      orderedEquals(await render(source, 1, false)),
    );
    for (final t in [.1, .25, .5, .75, .99, 1.0]) {
      expect(
        await render(corrected, t, true),
        orderedEquals(await render(corrected, t, false)),
      );
    }
  });
}
