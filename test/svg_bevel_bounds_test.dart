import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:path_drawing/path_drawing.dart';
import 'package:vector_math/vector_math_64.dart';
import 'package:mbsketch/core/rendering/svg_stroke_bounds.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'bevel bounds use straight edge rectangles without round corner padding',
    () {
      const d = 'M0 10L10 0L20 10';
      final r = math.sqrt(2);
      final b = svgStrokeBounds(
        path: parseSvgPathData(d),
        transform: Matrix4.identity(),
        width: 4,
        cap: 'butt',
        join: 'bevel',
        miterLimit: 4,
        pathData: d,
      )!;
      expect(b.left, closeTo(-r, 1e-9));
      expect(b.top, closeTo(-r, 1e-9));
      expect(b.right, closeTo(20 + r, 1e-9));
      expect(b.bottom, closeTo(10 + r, 1e-9));
    },
  );
}
