import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart';
import 'package:mbsketch/core/rendering/svg_rect_bounds.dart';
import 'package:mbsketch/core/rendering/svg_contours.dart';

void main() {
  test(
    'rotated miter rectangle includes corners beyond circular inflation',
    () {
      final matrix = Matrix4.identity()..rotateZ(math.pi / 4);
      final rect = svgMiterRectBounds(
        const Rect.fromLTWH(0, 0, 10, 10),
        2,
        matrix,
      );
      expect(rect.left, closeTo(-12 / math.sqrt(2), 1e-9));
      expect(rect.right, closeTo(12 / math.sqrt(2), 1e-9));
      expect(rect.top, closeTo(-math.sqrt(2), 1e-9));
    },
  );
  test('parser uses exact transformed corners and retains conservative fallback', () {
    Rect? painted;
    const source =
        '<svg width="100" height="100"><rect x="20" y="20" width="20" height="10" transform="rotate(30)" fill="none" stroke="black" stroke-width="4"/></svg>';
    final result = SvgContours.parse(source, onBounds: (_, p) => painted = p);
    expect(result.$2, isEmpty);
    final expected = svgMiterRectBounds(
      const Rect.fromLTWH(20, 20, 20, 10),
      4,
      Matrix4.identity()..rotateZ(math.pi / 6),
    );
    expect(painted!.left, closeTo(expected.left, 1e-9));
    expect(painted!.right, closeTo(expected.right, 1e-9));
    expect(result.$1.single.computeMetrics().single.length, closeTo(60, 1e-4));
    for (final attribute in [
      'rx="2"',
      'stroke-linejoin="bevel"',
      'stroke-dasharray="2 2"',
      'stroke-miterlimit="1"',
    ]) {
      final fallback = SvgContours.parse(
        source.replaceFirst('fill="none"', '$attribute fill="none"'),
      );
      expect(fallback.$2, isNotEmpty, reason: attribute);
    }
  });
}
