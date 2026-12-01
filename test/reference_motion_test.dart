import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/local_trace_svg.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/paint_reveal.dart';
import 'package:mbsketch/features/reference_studio/application/processing/reference_surfaces.dart';
import 'package:mbsketch/features/reference_studio/application/processing/reference_cutout.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('a containing frame never copies pale foreground ink from a partially overlapping child', () {
    const w = 100, h = 80;
    for (final foreground in [
      [219, 219, 219, 255],
      [235, 235, 235, 255],
      [153, 153, 153, 40],
    ]) {
      final pixels = Uint8List(w * h * 4),
          original = Int16List(w * h)..fillRange(0, w * h, -1);
      for (var y = 0; y < 56; y++) {
        for (var x = 0; x < 80; x++) {
          final n = y * w + x, edge = x < 3 || x > 76 || y < 3 || y > 52;
          original[n] = 0;
          pixels.setRange(
            n * 4,
            n * 4 + 4,
            edge ? [10, 10, 10, 255] : [153, 153, 153, 20],
          );
        }
      }
      for (var y = 40; y < 72; y++) {
        for (var x = 30; x < 70; x++) {
          final n = y * w + x;
          original[n] = 2;
          pixels.setRange(n * 4, n * 4 + 4, foreground);
        }
      }
      // An unrelated frame stroke lies inside the overlapping child's loose
      // rectangle, but outside its actual owned footprint.
      final frameStroke = 46 * w + 50;
      original[frameStroke] = 0;
      pixels.setRange(frameStroke * 4, frameStroke * 4 + 4, [20, 20, 20, 255]);
      final data = referenceSurfaces({
        'pixels': pixels,
        'width': w,
        'height': h,
        'owners': original,
        'crops': [
          const Rect.fromLTWH(0, 0, .8, .7),
          const Rect.fromLTWH(.1, .1, .1, .1),
          const Rect.fromLTWH(.3, .5, .4, .4),
        ],
        'automatic': [true, true, true],
        'ids': ['parent', 'contained-label', 'overlapping-child'],
      });
      final point = 45 * w + 35;
      expect((data['resolvedOwners'] as Int16List)[point], 2);
      expect(
        (data['surfaceOwners'] as Int16List)[point],
        isNot(0),
        reason: 'Do not copy a partial foreground child into its earlier parent layer.',
      );
      expect(
        (data['surfaceOwners'] as Int16List)[25 * w + 15],
        0,
        reason: 'Retain the actual parent texture away from the child.',
      );
      expect(
        (data['surfaceOwners'] as Int16List)[frameStroke],
        isNot(0),
        reason: 'A partial child bounding box must not repaint unrelated frame ink.',
      );
      final manual = referenceSurfaces({
        'pixels': pixels,
        'width': w,
        'height': h,
        'owners': original,
        'crops': [
          const Rect.fromLTWH(0, 0, .8, .7),
          const Rect.fromLTWH(.1, .1, .1, .1),
          const Rect.fromLTWH(.3, .5, .4, .4),
        ],
        'automatic': [true, true, false],
        'ids': ['parent', 'contained-label', 'overlapping-child'],
      });
      expect((manual['resolvedOwners'] as Int16List)[point], 2);
      expect(
        (manual['surfaceOwners'] as Int16List)[point],
        isNot(0),
        reason:
            'A partial manual mask must not acquire automatic reconstruction.',
      );
    }
  });
  test('enclosed panel has a continuous underpainting without copying later lettering; manual and exterior stay untouched', () async {
    const w = 40, h = 30;
    final pixels = Uint8List(w * h * 4);
    for (var y = 2; y < 28; y++) {
      for (var x = 2; x < 38; x++) {
        final n = (y * w + x) * 4;
        final border = x == 2 || x == 37 || y == 2 || y == 27;
        pixels.setRange(n, n + 4, [
          if (border) 20 else 250,
          if (border) 20 else 250,
          if (border) 20 else 250,
          255,
        ]);
      }
    }
    for (var y = 10; y < 20; y++) {
      for (var x = 12; x < 16; x++) {
        pixels.setRange((y * w + x) * 4, (y * w + x) * 4 + 4, [0, 0, 0, 255]);
      }
    }
    final input = <String, Object>{
      'pixels': pixels,
      'width': w,
      'height': h,
      'crops': [
        const Rect.fromLTWH(0, 0, 1, 1),
        const Rect.fromLTWH(.25, .25, .25, .5),
      ],
      'automatic': [true, true],
      'ids': ['frame', 'letter'],
    };
    final surface = referenceSurfaces(input);
    final owners = surface['surfaceOwners'] as Int16List;
    final colors = surface['surfaceColors'] as Uint8List;
    expect(owners[15 * w + 14], 0);
    expect(colors.sublist((15 * w + 14) * 4, (15 * w + 14) * 4 + 4), [
      250,
      250,
      250,
      255,
    ]);
    expect(owners[0], -1);
    expect(owners[2 * w + 5], -1);
    final manual = referenceSurfaces({
      ...input,
      'automatic': [false, true],
    });
    expect((manual['surfaceOwners'] as Int16List).every((v) => v == -1), true);
    final ownership = Int16List(w * h)..fillRange(0, w * h, 0);
    for (var y = 8; y < 22; y++) {
      for (var x = 10; x < 20; x++) {
        ownership[y * w + x] = 1;
      }
    }
    final rec = PictureRecorder();
    final canvas = Canvas(rec);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final n = (y * w + x) * 4;
        canvas.drawRect(
          Rect.fromLTWH(x.toDouble(), y.toDouble(), 1, 1),
          Paint()
            ..color = Color.fromARGB(
              pixels[n + 3],
              pixels[n],
              pixels[n + 1],
              pixels[n + 2],
            )
            ..isAntiAlias = false,
        );
      }
    }
    final pic = rec.endRecording(), image = await pic.toImage(w, h);
    final png = (await image.toByteData(format: ImageByteFormat.png))!.buffer
        .asUint8List();
    image.dispose();
    pic.dispose();
    final result = await applyCutoutOwnership(
      png,
      const Rect.fromLTWH(0, 0, 1, 1),
      ownership,
      0,
      w,
      h,
      unmasked: png,
      surfaces: surface,
    );
    final codec = await instantiateImageCodec(result),
        output = (await codec.getNextFrame()).image;
    final raw = (await output.toByteData(format: ImageByteFormat.rawRgba))!
        .buffer
        .asUint8List();
    expect(raw.sublist((15 * w + 14) * 4, (15 * w + 14) * 4 + 4), [
      250,
      250,
      250,
      255,
    ]);
    output.dispose();
    codec.dispose();
  });

  test('contour reveal follows vertical geometry, preserves every pixel and matches preview/export at intermediate frames', () async {
    final source = combineLocalTrace({
      'color': '<svg xmlns="http://www.w3.org/2000/svg" width="40" height="80"><path fill="#0066cc" d="M10 0H30V80H10Z"/></svg>',
      'pen': '<svg><path d="M20 0V80"/></svg>',
      'reveal': contourPaintReveal,
    });
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final g = Graphic(svg: source, width: 40, height: 80, duration: 1);
    final art = await store.load(g);
    expect(art.contourReveal, isNotNull);
    final project = DoodleProject(
      settings: const ProjectSettings(showBrand: false, hand: 4),
      scenes: [
        Scene(graphics: [g]),
      ],
    );
    final plan = await ProjectPlan.build(project, store);
    Future<Uint8List> render(double t, bool cache) async {
      final rec = PictureRecorder();
      DoodleRenderer(store).paintScene(
        Canvas(rec),
        project.settings,
        plan.segments.single.plan,
        t,
        showHand: false,
        usePreviewCache: cache,
      );
      final pic = rec.endRecording(), im = await pic.toImage(40, 80);
      final bytes = (await im.toByteData(format: ImageByteFormat.rawRgba))!
          .buffer
          .asUint8List();
      im.dispose();
      pic.dispose();
      return bytes;
    }

    final finalFrame = await render(1, false);
    var previous = 0;
    for (final t in [.1, .25, .5, .75, .99, 1.0]) {
      final frame = await render(t, false);
      expect(frame, orderedEquals(await render(t, true)));
      var painted = 0;
      for (var n = 0; n < frame.length; n += 4) {
        if (frame[n] < 200) {
          painted++;
          expect(frame.sublist(n, n + 4), finalFrame.sublist(n, n + 4));
        }
      }
      expect(painted, greaterThanOrEqualTo(previous));
      previous = painted;
      if (t == .5) {
        expect(frame[(10 * 40 + 25) * 4], 0);
        expect(frame[(70 * 40 + 15) * 4], 255);
      }
    }
    expect(art.contourReveal!.point(.5).dx, 20);
    expect(art.contourReveal!.point(.5).dy, closeTo(40, 1));
    final legacy = await store.load(
      g.copyWith(
        svg: source.replaceAll(contourPaintReveal, faithfulPaintReveal),
      ),
    );
    expect(legacy.contourReveal, isNull);
    expect(legacy.revealPaint, true);
  });

  test('reveal partition retains transparent holes, disconnected dots and all source pixels', () {
    final pixels = Uint8List(20 * 20 * 4);
    for (var i = 0; i < 400; i++) {
      if (i % 3 != 0) {
        pixels[i * 4 + 3] = 255;
        pixels[i * 4] = 70;
      }
    }
    final data = buildPaintReveal({
      'pixels': pixels,
      'width': 20,
      'height': 20,
      'seeds': <double>[1, 1, 0, 18, 18, 159],
      'points': List.filled(160, Offset.zero),
    });
    final labels = data['labels'] as Int16List;
    for (var n = 0; n < 400; n++) {
      expect(labels[n], n % 3 == 0 ? -1 : inInclusiveRange(0, 159));
    }
  });
  test('different letter heights keep a shared baseline in spatial order', () {
    final samples = PaintReveal.samples([
      Path()..addRect(const Rect.fromLTWH(0, 0, 10, 40)),
      Path()..addRect(const Rect.fromLTWH(20, 15, 10, 25)),
      Path()..addRect(const Rect.fromLTWH(40, 0, 10, 40)),
    ], const Size(60, 40));
    final points = samples['points'] as List<Offset>;
    final middle = points.indexWhere((p) => p.dx >= 20 && p.dx <= 30);
    final last = points.indexWhere((p) => p.dx >= 40);
    expect(middle, greaterThan(0));
    expect(last, greaterThan(middle));
  });

  test(
    'new reference hand is smaller while legacy hand placement stays unchanged',
    () async {
      final store = ArtworkStore();
      addTearDown(store.dispose);
      final rec = PictureRecorder();
      Canvas(rec).drawRect(
        const Rect.fromLTWH(0, 0, 20, 20),
        Paint()..color = const Color(0xffff00ff),
      );
      final pic = rec.endRecording();
      store.hands[0] = await pic.toImage(20, 20);
      pic.dispose();
      store.handSizes[0] = const Size(20, 20);
      final source = combineLocalTrace({
        'color': '<svg xmlns="http://www.w3.org/2000/svg" width="40" height="80"><path fill="#000000" d="M10 0H30V80H10Z"/></svg>',
        'pen': '<svg><path d="M20 0V80"/></svg>',
        'reveal': contourPaintReveal,
      });
      Future<int> count(String svg) async {
        final project = DoodleProject(
          settings: const ProjectSettings(showBrand: false, hand: 0),
          scenes: [
            Scene(
              graphics: [Graphic(svg: svg, width: 40, height: 80, duration: 1)],
            ),
          ],
        );
        final plan = await ProjectPlan.build(project, store);
        final rec = PictureRecorder();
        DoodleRenderer(store).paintScene(
          Canvas(rec),
          project.settings,
          plan.segments.single.plan,
          .1,
        );
        final pic = rec.endRecording(), im = await pic.toImage(100, 100);
        final raw = (await im.toByteData(format: ImageByteFormat.rawRgba))!
            .buffer
            .asUint8List();
        var count = 0;
        for (var n = 0; n < raw.length; n += 4) {
          if (raw[n] > 250 && raw[n + 1] < 5 && raw[n + 2] > 250) count++;
        }
        im.dispose();
        pic.dispose();
        return count;
      }

      expect(await count(source), inInclusiveRange(100, 121));
      expect(
        await count(source.replaceAll(contourPaintReveal, faithfulPaintReveal)),
        400,
      );
    },
  );

  test(
    'translucent frame surface does not steal a child highlight or manual ink',
    () {
      const w = 100, h = 80;
      final pixels = Uint8List(w * h * 4), original = Int16List(w * h);
      for (var y = 2; y < 78; y++) {
        for (var x = 2; x < 98; x++) {
          final n = y * w + x, i = n * 4;
          final edge = x < 5 || x > 94 || y < 5 || y > 74;
          pixels.setRange(
            i,
            i + 4,
            edge ? [10, 10, 10, 255] : [153, 153, 153, 20],
          );
          if (x >= 20 && x < 40 && y >= 20 && y < 30) {
            original[n] = 1;
            pixels.setRange(i, i + 4, [235, 235, 235, 255]);
          }
          if (x >= 50 && x < 70 && y >= 40 && y < 50) {
            original[n] = 2;
            pixels.setRange(i, i + 4, [0, 0, 0, 255]);
          }
        }
      }
      final data = referenceSurfaces({
        'pixels': pixels,
        'width': w,
        'height': h,
        'owners': original,
        'crops': [
          const Rect.fromLTWH(0, 0, 1, 1),
          const Rect.fromLTWH(.2, .25, .2, .125),
          const Rect.fromLTWH(.5, .5, .2, .125),
        ],
        'automatic': [true, true, false],
        'ids': ['frame', 'highlight', 'manual'],
      });
      final resolved = data['resolvedOwners'] as Int16List;
      expect(resolved[25 * w + 25], 1);
      expect(resolved[45 * w + 55], 2);
      final under = data['surfaceColors'] as Uint8List;
      expect(under[(25 * w + 25) * 4 + 3], 20);
      expect((data['surfaceReplace'] as Uint8List)[2 * w + 20], 0);
    },
  );
  test('pale-only artwork has no phantom pen and its fill never exceeds original alpha', () async {
    final source = combineLocalTrace({
      'color': '<svg xmlns="http://www.w3.org/2000/svg" width="20" height="20"><path fill="#eeeeee" fill-opacity="0.5" d="M0 0H20V20H0Z"/></svg>',
      'pen': '<svg><path d="M0 0H20V20H0Z"/></svg>',
      'reveal': contourPaintReveal,
    });
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final art = await store.load(Graphic(svg: source));
    expect(art.contourReveal!.hasInk, false);
    for (final progress in [.25, .5, .75, 1.0]) {
      final rec = PictureRecorder(), bounds = const Rect.fromLTWH(0, 0, 20, 20);
      final c = Canvas(rec)..saveLayer(bounds, Paint());
      art.paint(c);
      c.saveLayer(bounds, Paint()..blendMode = BlendMode.dstIn);
      art.contourReveal!.paintMask(c, progress, fillProgress: progress);
      c.restore();
      c.restore();
      final pic = rec.endRecording(), im = await pic.toImage(20, 20);
      final raw = (await im.toByteData(format: ImageByteFormat.rawRgba))!.buffer
          .asUint8List();
      expect(raw[(10 * 20 + 10) * 4 + 3], closeTo(128 * progress, 2));
      im.dispose();
      pic.dispose();
    }
  });
}
