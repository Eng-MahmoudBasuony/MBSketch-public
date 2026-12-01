import 'dart:ui';

import 'package:vector_math/vector_math_64.dart';

/// A square-corner rectangle with miter joins is its outer rectangle, then
/// transformed. Inflating the already transformed bounds loses miter corners.
Rect svgMiterRectBounds(Rect rect, double strokeWidth, Matrix4 matrix) {
  final outer = rect.inflate(strokeWidth / 2);
  Offset transform(Offset p) => Offset(
    matrix.entry(0, 0) * p.dx + matrix.entry(0, 1) * p.dy + matrix.entry(0, 3),
    matrix.entry(1, 0) * p.dx + matrix.entry(1, 1) * p.dy + matrix.entry(1, 3),
  );
  final points = [
    outer.topLeft,
    outer.topRight,
    outer.bottomRight,
    outer.bottomLeft,
  ].map(transform);
  Rect? bounds;
  for (final p in points) {
    final point = Rect.fromLTWH(p.dx, p.dy, 0, 0);
    bounds = bounds == null ? point : bounds.expandToInclude(point);
  }
  return bounds!;
}
