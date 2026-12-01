import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/svg_stroke_bounds.dart';
import 'package:path_drawing/path_drawing.dart';
import 'package:vector_math/vector_math_64.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('acute polyline miter extends beyond the bevel envelope', () {
    const points = [Offset(0, 10), Offset(10, 0), Offset(20, 10)];
    final path = Path()
      ..moveTo(0, 10)
      ..lineTo(10, 0)
      ..lineTo(20, 10);
    final transform = Matrix4.diagonal3Values(2, 3, 1);
    final miter = svgStrokeBounds(
      path: path,
      transform: transform,
      width: 4,
      cap: 'butt',
      join: 'miter',
      miterLimit: 4,
      polyline: points,
    )!;
    final bevel = svgStrokeBounds(
      path: path,
      transform: transform,
      width: 4,
      cap: 'butt',
      join: 'miter',
      miterLimit: 1,
      polyline: points,
    )!;
    expect(miter.top, closeTo(-6 * math.sqrt(2), 1e-9));
    expect(bevel.top, closeTo(-3 * math.sqrt(2), 1e-9));
    expect(miter.left, closeTo(-2 * math.sqrt(2), 1e-9));
    expect(miter.right, closeTo(40 + 2 * math.sqrt(2), 1e-9));
  });

  test(
    'path curves, command joins and square caps get finite paint bounds',
    () {
      const data = 'M10 50 C10 10 90 10 90 50 L120 20';
      final path = parseSvgPathData(data);
      final bounds = svgStrokeBounds(
        path: path,
        transform: Matrix4.identity()..setEntry(0, 1, .35),
        width: 8,
        cap: 'square',
        join: 'miter',
        miterLimit: 4,
        pathData: data,
      );
      expect(bounds, isNotNull);
      // Analytic transformed cubic minimum minus affine pen support.
      expect(bounds!.left, closeTo(21.6249536155, 1e-8));
      expect(bounds.right, greaterThan(127));
      expect(bounds.top, lessThan(17));
      expect(bounds.bottom, greaterThan(50));
    },
  );

  test(
    'complex stroked SVG crops to paint instead of the full viewport',
    () async {
      final store = ArtworkStore();
      addTearDown(store.dispose);
      final artwork = await store.load(
        Graphic(
          svg: '''<svg width="400" height="300" viewBox="0 0 400 300">
          <path d="M40 100 C40 30 160 30 160 100 L210 45"
            fill="none" stroke="#111" stroke-width="12"
            stroke-linecap="square" stroke-linejoin="miter"/>
          <polygon points="240,90 280,30 320,90" fill="none"
            stroke="#246bfd" stroke-width="10" stroke-linejoin="bevel"/>
        </svg>''',
        ),
      );
      expect(artwork.warnings, isEmpty);
      expect(artwork.size.width, lessThan(310));
      expect(artwork.size.height, lessThan(120));
      expect(artwork.paths, hasLength(2));
    },
  );

  test('supported dashes resolve while vector effects retain the viewport', () {
    for (final attribute in [
      'stroke-dasharray="8 5"',
      'vector-effect="non-scaling-stroke"',
    ]) {
      final result = SvgContours.parse(
        '<svg width="300" height="200"><path d="M10 20L50 20L60 40" '
        'fill="none" stroke="black" stroke-width="10" $attribute/></svg>',
      );
      if (attribute.startsWith('stroke-dasharray')) {
        expect(result.$2, isEmpty);
        expect(
          result.$1.single.computeMetrics().single.length,
          closeTo(62.360679775, .0001),
        );
      } else {
        expect(result.$2.single, contains('viewport bounds retained'));
      }
    }
  });

  test(
    'stroke envelopes contain rendered pixels across joins and transforms',
    () async {
      final shapes = [
        'M30 80L70 20L85 90',
        'M30 30L90 30L90 90L30 90L30 30Z',
        'M30 30L90 30L90 30L90 90L30 90Z',
        'M30 80C30 20 90 20 90 80L110 30',
        'M30 30L60 60ZL100 80',
      ];
      for (final data in shapes) {
        for (final join in StrokeJoin.values) {
          for (final cap in StrokeCap.values) {
            final matrix = Matrix4.identity()
              ..translateByDouble(100, 60, 0, 1)
              ..rotateZ(.4)
              ..setEntry(0, 1, -.65);
            final path = parseSvgPathData(data);
            final bounds = svgStrokeBounds(
              path: path,
              transform: matrix,
              width: 12,
              cap: cap.name,
              join: join.name,
              miterLimit: 4,
              pathData: data,
            )!;
            final recorder = PictureRecorder();
            Canvas(recorder)
              ..transform(matrix.storage)
              ..drawPath(
                path,
                Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = 12
                  ..strokeCap = cap
                  ..strokeJoin = join
                  ..strokeMiterLimit = 4,
              );
            final picture = recorder.endRecording();
            final image = await picture.toImage(300, 250);
            final pixels = (await image.toByteData())!;
            final safe = bounds.inflate(1); // pixel coverage / antialiasing
            for (var y = 0; y < 250; y++) {
              for (var x = 0; x < 300; x++) {
                if (pixels.getUint8((y * 300 + x) * 4 + 3) > 10) {
                  expect(
                    safe.contains(Offset(x + .5, y + .5)),
                    isTrue,
                    reason:
                        '$data ${join.name} ${cap.name}: $x,$y outside $bounds',
                  );
                }
              }
            }
            image.dispose();
            picture.dispose();
          }
        }
      }
    },
  );

  test(
    'zero-width strokes do not warn and unknown vector effects stay guarded',
    () {
      final zero = SvgContours.parse(
        '<svg width="100" height="100"><path d="M10 10L20 20" '
        'stroke="black" stroke-width="0"/></svg>',
      );
      expect(zero.$2, isEmpty);
      final unknown = SvgContours.parse(
        '<svg width="100" height="100"><path d="M10 10L20 20" '
        'stroke="black" vector-effect="fixed-position"/></svg>',
      );
      expect(unknown.$2.single, contains('viewport bounds retained'));
    },
  );
}
