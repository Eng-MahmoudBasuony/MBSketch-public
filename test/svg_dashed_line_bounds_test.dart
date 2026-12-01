import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart';
import 'package:mbsketch/core/rendering/svg_dashed_line_bounds.dart';
import 'package:mbsketch/core/rendering/svg_contours.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('dash endpoints bound only visible positive line intervals', () {
    Rect? bounds(double offset) => svgDashedLineBounds(
      const Offset(10, 10),
      const Offset(105, 10),
      4,
      'butt',
      Matrix4.identity(),
      [10, 10],
      offset,
    );
    expect(bounds(0), const Rect.fromLTRB(10, 8, 100, 12));
    expect(bounds(5), const Rect.fromLTRB(10, 8, 95, 12));
    expect(bounds(-15), bounds(5));
    expect(bounds(25), bounds(5));
    expect(
      svgDashedLineBounds(
        const Offset(10, 10),
        const Offset(105, 10),
        4,
        'square',
        Matrix4.identity(),
        [10],
        0,
      ),
      const Rect.fromLTRB(8, 8, 102, 12),
    );
  });
  test('SVG integration preserves full animation length while resolving painted bounds', () {
    final timing = <double>[];
    Rect? painted;
    final result = SvgContours.parse(
      '<svg xmlns="http://www.w3.org/2000/svg" width="400" height="300"><line x1="10" y1="10" x2="105" y2="10" stroke="black" stroke-width="4" stroke-dasharray="10 10"/></svg>',
      onStrokeLengths: timing.addAll,
      onBounds: (_, p) => painted = p,
    );
    expect(result.$2, isEmpty);
    expect(painted, const Rect.fromLTRB(10, 8, 100, 12));
    expect(timing.single, 95);
    expect(result.$1.single.computeMetrics().single.length, 95);
  });
}
