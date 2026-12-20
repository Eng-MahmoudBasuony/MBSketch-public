import 'dart:math' as math;
import 'dart:ui';

import 'brush_profile.dart';
import 'color_stroke.dart';

const adaptiveColorKey = 'FlutterAdaptiveColorV1';

bool isColorLoop(List<Offset> points, double length) =>
    points.length > 3 && (points.first - points.last).distance < length * .18;

/// Measurements in finish pixels. Enclosed lines increase work without
/// creating a second coat over the same region.
final class ColorContour {
  ColorContour(
    this.points, {
    this.owner,
    this.detailLength = 0,
    this.details = 0,
  });

  final String? owner;
  final List<Offset> points;
  final double detailLength;
  final int details;

  late final double length = _length();
  late final bool closed = isColorLoop(points, length);
  late final double area = _area();

  double _length() {
    var sum = 0.0;
    for (var i = 1; i < points.length; i++) {
      sum += (points[i] - points[i - 1]).distance;
    }
    return sum;
  }

  double _area() {
    var sum = 0.0;
    var a = points.last;
    for (final b in points) {
      sum += a.dx * b.dy - a.dy * b.dx;
      a = b;
    }
    return sum.abs() / 2;
  }

  double get complexity {
    final compact = closed
        ? 2 * math.sqrt(math.pi * area)
        : (points.last - points.first).distance;
    final bends = 1 - compact / length;
    return (bends * .8 + .24 * detailLength / length + .045 * details).clamp(
      0.0,
      1.0,
    );
  }

  // Normalize area by brush width to obtain an equivalent travel distance.
  double work(double brush) {
    final travel = closed ? .34 * length + .85 * area / brush : .55 * length;
    return (travel + .45 * brush) * (1 + complexity);
  }
}

/// In free timing mode allow for the background and for lifting the pen.
/// With a narration clock only the relative weights are used.
double suggestedColorSeconds(Size size, Iterable<ColorContour> contours) {
  final brush = size.shortestSide * .095;
  final travel = contours
      .take(96)
      .where((c) => c.length >= brush * .2)
      .fold(0.0, (sum, c) => sum + c.work(brush));
  return (.55 + travel / size.longestSide * .86).clamp(.65, 12.0);
}

Iterable<ColorStroke> colorStrokes(
  Size size,
  double seconds,
  Iterable<ColorContour> contours, {
  required bool adaptive,
}) sync* {
  final brush = size.shortestSide * .095;
  final items = contours
      .take(96)
      .where(
        (c) =>
            c.points.length >= 2 && c.length.isFinite && c.length >= brush * .2,
      )
      .toList();
  final total = adaptive
      ? items.fold(0.0, (sum, c) => sum + c.work(brush))
      : 0.0;
  for (final (index, c) in items.indexed) {
    final weight = adaptive ? c.work(brush) : 0.0;
    final style = adaptive
        ? BrushProfile(index, c.complexity, seconds * weight / total)
        : null;
    final passes = c.closed
        ? hatch(c.points, brush, style: style).toList()
        : [ColorStroke.ribbon(c.points, brush * .14, style: style)];
    if (!adaptive) {
      yield* passes;
      continue;
    }
    final distance = passes.fold(0.0, (sum, s) => sum + s.weight);
    for (final pass in passes) {
      yield ColorStroke(
        weight * pass.weight / distance,
        pass.sample,
        owner: c.owner,
      );
    }
  }
}
