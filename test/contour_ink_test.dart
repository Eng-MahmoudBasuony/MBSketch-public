import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/paint_reveal.dart';
import 'package:mbsketch/core/rendering/contour_ink.dart';
import 'package:mbsketch/core/rendering/stroke_route.dart';

import 'dart:typed_data';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ArtworkStore store;
  setUp(() => store = ArtworkStore());
  tearDown(() => store.dispose());

  Future<PaintReveal> load(
    String route, {
    String color = '#102443',
    String width = '2',
  }) async {
    final art = await store.load(
      Graphic(
        svg:
            '<svg xmlns="http://www.w3.org/2000/svg" width="100" height="60" '
            'data-mbsketch-reveal="contour-paint-v2" data-mbsketch-strokes-v1="$route">'
            '<rect width="100" height="60" fill="#f0f0ff"/>'
            '<g fill="none" stroke="$color" stroke-width="$width">'
            '<path d="M10 10H90 M10 50H90"/></g></svg>',
      ),
    );
    return art.contourReveal!;
  }

  test('the nib slows at a corner and seeks reproduce the same position', () {
    final pixels = Uint8List(100 * 100 * 4)..fillRange(0, 100 * 100 * 4, 255);
    final ink = ContourInk(pixels, 100, 1);
    ink.trace(0xffffff, 2, [
      for (int i = 0; i <= 40; i++) Offset(10 + i.toDouble(), 10),
      for (int i = 1; i <= 40; i++) Offset(50, 10 + i.toDouble()),
    ]);
    final motion = ink.build()!;
    double speed(double t) =>
        (motion.at(t + .02) - motion.at(t - .02)).distance;
    expect(speed(.5), lessThan(speed(.25)));
    expect(motion.at(.5), const Offset(50, 10));
    expect(motion.at(1), const Offset(50, 50));
    expect(motion.at(.5), const Offset(50, 10));
  });

  test('outline priority keeps details together without overriding ordinary strokes', () {
    PenStroke stroke(int id, double x, double length, bool closed) => PenStroke(
      id,
      Offset(x, closed ? 0 : 10),
      Offset(x, closed ? 0 : 10),
      length,
      closed,
    );
    final strokes = [
      stroke(1, 0, 100, true),
      stroke(2, 5, 4, false),
      stroke(3, 20, 90, true),
      stroke(4, 4, 5, false),
    ];
    final sorted = optimizeTravel(strokes, outlinesFirst: true);
    expect(sorted.map((s) => s.id), [1, 3, 2, 4]);
    expect(optimizeTravel(strokes).map((s) => s.id), [1, 4, 2, 3]);
    expect(optimizeTravel(sorted, outlinesFirst: true), same(sorted));
  });
  test('the painted edge tracks the same pen in either direction', () async {
    for (final sign in [1, -1]) {
      final reveal = await load('1,${sign * 2},3');
      for (final progress in [.07, .19, .32, .41]) {
        final recorder = PictureRecorder();
        final tip = reveal.paintMask(Canvas(recorder), progress);
        expect(tip, reveal.point(progress));
        expect(tip.dy, closeTo(10, .01));
        final picture = recorder.endRecording();
        final image = await picture.toImage(100, 60);
        final bytes = (await image.toByteData())!;
        int alpha(int x, int y) => bytes.getUint8((y * 100 + x) * 4 + 3);
        expect(alpha(tip.dx.floor(), 10), greaterThan(0));
        expect(alpha(tip.dx.floor() + sign * 3, 10), 0);
        expect(alpha(50, 30), 0);
        expect(alpha(50, 50), 0);
        image.dispose();
        picture.dispose();
      }
    }
  });
  test('travel between disjoint strokes leaves no ink', () async {
    final reveal = await load('1,2,3');
    final recorder = PictureRecorder();
    final tip = reveal.paintMask(Canvas(recorder), .5);
    expect(tip.dy, closeTo(24, .01));
    final picture = recorder.endRecording();
    final image = await picture.toImage(100, 60);
    final bytes = (await image.toByteData())!;
    expect(bytes.getUint8((30 * 100 + 50) * 4 + 3), 0);
    image.dispose();
    picture.dispose();
  });
  test(
    'unrouted, invalid, thin and named-color art keep the source masks',
    () async {
      for (final reveal in [
        await load(''),
        await load('1,1,3'),
        await load('1,2,3', color: 'navy'),
        await load('1,2,3', width: '.1'),
      ]) {
        expect(reveal.masks, hasLength(PaintReveal.steps));
      }
    },
  );
}
