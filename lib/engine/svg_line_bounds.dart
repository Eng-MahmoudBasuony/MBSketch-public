import 'dart:math' as math;
import 'dart:ui';

import 'package:vector_math/vector_math_64.dart';

/// Exact affine bounds for an undashed, non-degenerate SVG line stroke.
Rect? svgLineBounds(
  Offset start,
  Offset end,
  double width,
  String cap,
  Matrix4 matrix,
) {
  final delta = end - start;
  if (delta.distance == 0 ||
      width <= 0 ||
      !['butt', 'round', 'square'].contains(cap)) {
    return null;
  }
  final unit = delta / delta.distance;
  final radius = width / 2;
  Offset transform(Offset p) => Offset(
    matrix.entry(0, 0) * p.dx + matrix.entry(0, 1) * p.dy + matrix.entry(0, 3),
    matrix.entry(1, 0) * p.dx + matrix.entry(1, 1) * p.dy + matrix.entry(1, 3),
  );
  if (cap == 'round') {
    final a = transform(start), b = transform(end);
    final dx =
        radius *
        math.sqrt(
          math.pow(matrix.entry(0, 0), 2) + math.pow(matrix.entry(0, 1), 2),
        );
    final dy =
        radius *
        math.sqrt(
          math.pow(matrix.entry(1, 0), 2) + math.pow(matrix.entry(1, 1), 2),
        );
    return Rect.fromLTRB(
      math.min(a.dx, b.dx) - dx,
      math.min(a.dy, b.dy) - dy,
      math.max(a.dx, b.dx) + dx,
      math.max(a.dy, b.dy) + dy,
    );
  }
  final normal = Offset(-unit.dy, unit.dx) * radius;
  final extension = cap == 'square' ? unit * radius : Offset.zero;
  final points = [
    start - extension + normal,
    start - extension - normal,
    end + extension + normal,
    end + extension - normal,
  ].map(transform).toList();
  return Rect.fromLTRB(
    points.map((p) => p.dx).reduce(math.min),
    points.map((p) => p.dy).reduce(math.min),
    points.map((p) => p.dx).reduce(math.max),
    points.map((p) => p.dy).reduce(math.max),
  );
}
