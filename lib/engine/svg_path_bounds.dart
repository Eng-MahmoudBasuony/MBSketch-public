import 'dart:math' as math;
import 'dart:ui';

import 'package:path_parsing/path_parsing.dart';
import 'package:vector_math/vector_math_64.dart';

/// Tight bounds use cubic extrema after the affine transform, not control points.
Rect? svgPathBounds(String data, Matrix4 transform) {
  final proxy = _BoundsProxy(transform), normalizer = SvgPathNormalizer();
  for (final segment in SvgPathStringSource(data).parseSegments()) {
    normalizer.emitSegment(segment, proxy);
  }
  return proxy.bounds;
}

class _BoundsProxy extends PathProxy {
  _BoundsProxy(this.matrix);
  final Matrix4 matrix;
  Rect? bounds;
  Offset current = Offset.zero, start = Offset.zero;
  Offset point(double x, double y) => Offset(
    matrix.entry(0, 0) * x + matrix.entry(0, 1) * y + matrix.entry(0, 3),
    matrix.entry(1, 0) * x + matrix.entry(1, 1) * y + matrix.entry(1, 3),
  );
  void include(Offset p) {
    bounds = bounds == null
        ? Rect.fromLTRB(p.dx, p.dy, p.dx, p.dy)
        : bounds!.expandToInclude(Rect.fromLTRB(p.dx, p.dy, p.dx, p.dy));
  }

  @override
  void moveTo(double x, double y) {
    current = point(x, y);
    start = current;
  }

  @override
  void lineTo(double x, double y) {
    include(current);
    current = point(x, y);
    include(current);
  }

  @override
  void close() {
    include(current);
    include(start);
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
    final p0 = current,
        p1 = point(x1, y1),
        p2 = point(x2, y2),
        p3 = point(x3, y3);
    include(p0);
    include(p3);
    for (final t in {
      ...roots(p0.dx, p1.dx, p2.dx, p3.dx),
      ...roots(p0.dy, p1.dy, p2.dy, p3.dy),
    }) {
      final u = 1 - t;
      include(
        p0 * (u * u * u) +
            p1 * (3 * u * u * t) +
            p2 * (3 * u * t * t) +
            p3 * (t * t * t),
      );
    }
    current = p3;
  }

  Iterable<double> roots(double a, double b, double c, double d) sync* {
    final aa = -a + 3 * b - 3 * c + d, bb = 2 * (a - 2 * b + c), cc = b - a;
    if (aa.abs() < 1e-12) {
      if (bb.abs() > 1e-12) {
        final t = -cc / bb;
        if (t > 0 && t < 1) yield t;
      }
      return;
    }
    final disc = bb * bb - 4 * aa * cc;
    if (disc < 0) return;
    final root = math.sqrt(disc);
    for (final t in [(-bb + root) / (2 * aa), (-bb - root) / (2 * aa)]) {
      if (t > 0 && t < 1) yield t;
    }
  }
}
