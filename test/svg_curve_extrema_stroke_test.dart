import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/svg_stroke_bounds.dart';
import 'package:path_drawing/path_drawing.dart';
import 'package:vector_math/vector_math_64.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'round stroke envelope uses curve extrema instead of control points',
    () {
      const data = 'M30 30 C30 130 130 130 130 30';
      final bounds = svgStrokeBounds(
        path: parseSvgPathData(data),
        transform: Matrix4.identity(),
        width: 10,
        cap: 'round',
        join: 'round',
        miterLimit: 4,
        pathData: data,
      );
      expect(bounds, const Rect.fromLTRB(25, 25, 135, 110));
    },
  );
}
