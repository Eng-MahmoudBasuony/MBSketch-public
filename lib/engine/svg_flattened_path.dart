// HFD arithmetic adapted from .NET Foundation WPF CBezierFlattener (MIT).
// See docs/SVG_FLATTENING.md for source and compatibility scope.
import 'svg_arc_cubics.dart';

import 'dart:math' as math;
import 'dart:ui';

import 'package:path_parsing/path_parsing.dart';
import 'package:vector_math/vector_math_64.dart';

/// WPF-compatible cubic subdivision in document space. Retains explicit-edge
/// timing by default. SVG animation includes the closing edge materialized by
/// WPF GetFlattenedPathGeometry; the raw parser contract remains available.
(Path, List<double>)? svgFlattenedPath(
  String data,
  Matrix4 matrix, {
  bool includeClosingEdge = false,
}) {
  // Preserve the established straight-path representation.
  if (!RegExp('[cCsSqQtTaA]').hasMatch(data)) {
    return null;
  }
  final sink = _FlattenedPath(matrix, includeClosingEdge);
  final normalizer = SvgPathNormalizer();
  for (final segment in SvgPathStringSource(data).parseSegments()) {
    final arc =
        segment.command.name == 'arcToAbs' ||
        segment.command.name == 'arcToRel';
    if (arc) {
      final start = sink.local;
      final end =
          Offset(segment.x, segment.y) +
          (segment.command.name == 'arcToRel' ? start : Offset.zero);
      sink.ignore = true;
      normalizer.emitSegment(segment, sink);
      sink.ignore = false;
      final curves = wpfArcCubics(
        start,
        end,
        segment.r1,
        segment.r2,
        segment.arcAngle,
        segment.largeArcFlag,
        segment.sweepFlag,
      );
      if (curves.isEmpty) {
        sink.lineTo(end.dx, end.dy);
      }
      for (final c in curves) {
        sink.cubicTo(c[0].dx, c[0].dy, c[1].dx, c[1].dy, c[2].dx, c[2].dy);
      }
    } else {
      normalizer.emitSegment(segment, sink);
    }
  }
  sink.finish();
  return (sink.path, List.unmodifiable(sink.lengths));
}

class _FlattenedPath extends PathProxy {
  _FlattenedPath(this.matrix, this.includeClosingEdge);
  final bool includeClosingEdge;
  final Matrix4 matrix;
  bool ignore = false;
  Offset local = Offset.zero, localStart = Offset.zero;
  final path = Path();
  final lengths = <double>[];
  Offset current = Offset.zero, start = Offset.zero;
  double length = 0;
  bool hasSegments = false;
  Offset world(double x, double y) => Offset(
    matrix.entry(0, 0) * x + matrix.entry(0, 1) * y + matrix.entry(0, 3),
    matrix.entry(1, 0) * x + matrix.entry(1, 1) * y + matrix.entry(1, 3),
  );
  void finish() {
    if (hasSegments) lengths.add(length);
    length = 0;
    hasSegments = false;
  }

  @override
  void moveTo(double x, double y) {
    if (ignore) return;
    local = localStart = Offset(x, y);
    finish();
    current = start = world(x, y);
    path.moveTo(current.dx, current.dy);
  }

  void emit(Offset point) {
    length += (point - current).distance;
    path.lineTo(point.dx, point.dy);
    current = point;
    hasSegments = true;
  }

  @override
  void lineTo(double x, double y) {
    if (ignore) return;
    local = Offset(x, y);
    emit(world(x, y));
  }

  @override
  void close() {
    if (ignore) return;
    local = localStart;
    if (includeClosingEdge && hasSegments) emit(start);
    path.close();
    finish();
    current = start;
  }

  @override
  void cubicTo(
    double x1,
    double y1,
    double x2,
    double y2,
    double x3,
    double y3,
  ) {
    if (ignore) return;
    local = Offset(x3, y3);
    final p1 = world(x1, y1), p2 = world(x2, y2), end = world(x3, y3);
    var e0 = current, e1 = end - current;
    var e2 = (p1 - p2 * 2 + end) * 6, e3 = (current - p1 * 2 + p2) * 6;
    var steps = 1;
    var step = 1.0;
    double norm(Offset p) => math.max(p.dx.abs(), p.dy.abs());
    void halve() {
      e2 = (e2 + e3) * .125;
      e1 = (e1 - e2) * .5;
      e3 *= .25;
      steps *= 2;
      step *= .5;
    }

    while ((norm(e2) > 1.5 || norm(e3) > 1.5) && step > 1e-3) {
      halve();
    }
    while (steps > 1) {
      e0 += e1;
      final old = e2;
      e1 += old;
      e2 = e2 + old - e3;
      e3 = old;
      emit(e0);
      steps--;
      if (norm(e2) > 1.5 && step > 1e-3) {
        halve();
      } else {
        while (steps.isEven) {
          final doubled = e2 * 2 - e3;
          if (norm(e3) > .375 || norm(doubled) > .375) break;
          e1 = e1 * 2 + e2;
          e3 *= 4;
          e2 = doubled * 4;
          steps ~/= 2;
          step *= 2;
        }
      }
    }
    emit(end);
  }
}
