import 'dart:math' as math;
import 'dart:ui';

import 'package:vector_math/vector_math_64.dart';

import 'svg_line_bounds.dart';
import 'svg_stroke_bounds.dart';

/// Exact envelopes of positive dash intervals on a straight line. Includes
/// affine and settled scalar pens; unresolved patterns keep viewport fallback.
Rect? svgDashedLineBounds(
  Offset start,
  Offset end,
  double width,
  String cap,
  Matrix4 matrix,
  List<double> pattern,
  double offset,
) {
  final distance = (end - start).distance;
  if (distance <= 0 ||
      !distance.isFinite ||
      !offset.isFinite ||
      pattern.isEmpty ||
      pattern.any((v) => !v.isFinite || v <= 0)) {
    return null;
  }
  final intervals = pattern.length.isOdd ? [...pattern, ...pattern] : pattern;
  final period = intervals.fold(0.0, (a, b) => a + b);
  if (!period.isFinite || period <= 0) return null;
  var phase = offset % period, index = 0;
  while (phase >= intervals[index]) {
    phase -= intervals[index];
    index = (index + 1) % intervals.length;
  }
  var cursor = 0.0, remaining = intervals[index] - phase;
  Rect? result;
  final direction = (end - start) / distance;
  Offset world(Offset p) => Offset(
    matrix.entry(0, 0) * p.dx + matrix.entry(0, 1) * p.dy + matrix.entry(0, 3),
    matrix.entry(1, 0) * p.dx + matrix.entry(1, 1) * p.dy + matrix.entry(1, 3),
  );
  var iterations = 0;
  while (cursor < distance) {
    if (++iterations > 10000) return null;
    final stop = math.min(distance, cursor + remaining);
    if (stop <= cursor) return null;
    if (index.isEven) {
      final a = start + direction * cursor, b = start + direction * stop;
      final affine = svgLineBounds(a, b, width, cap, matrix);
      final settled = svgLineBounds(
        world(a),
        world(b),
        svgSettledStrokeWidth(width, matrix),
        cap,
        Matrix4.identity(),
      );
      if (affine == null || settled == null) return null;
      final bounds = affine.expandToInclude(settled);
      result = result?.expandToInclude(bounds) ?? bounds;
    }
    cursor = stop;
    index = (index + 1) % intervals.length;
    remaining = intervals[index];
  }
  return result;
}
