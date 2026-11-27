import 'dart:ui';

import 'package:path_parsing/path_parsing.dart';
import 'package:vector_math/vector_math_64.dart';

/// WPF's GetTotalLength sums explicit segments, not the IsClosed closing edge.
/// The raw parser keeps that distinction. SVG animation requests closure because
/// WPF GetFlattenedPathGeometry materializes that edge as an explicit segment.
List<double> svgStrokeLengths(
  String data,
  Matrix4 transform, {
  bool includeClosingEdge = false,
}) {
  final proxy = _ExplicitSegments(transform, includeClosingEdge);
  final normalizer = SvgPathNormalizer();
  for (final segment in SvgPathStringSource(data).parseSegments()) {
    normalizer.emitSegment(segment, proxy);
  }
  proxy.finish();
  return List.unmodifiable(proxy.lengths);
}

class _ExplicitSegments extends PathProxy {
  _ExplicitSegments(this.transform, this.includeClosingEdge);
  final bool includeClosingEdge;
  final Matrix4 transform;
  final List<double> lengths = [];
  Path path = Path();
  Offset start = Offset.zero;
  bool hasSegments = false;
  void finish() {
    if (!hasSegments) return;
    lengths.add(
      path
          .transform(transform.storage)
          .computeMetrics()
          .fold(0.0, (sum, metric) => sum + metric.length),
    );
    hasSegments = false;
  }

  @override
  void moveTo(double x, double y) {
    finish();
    start = Offset(x, y);
    path = Path()..moveTo(x, y);
  }

  @override
  void lineTo(double x, double y) {
    path.lineTo(x, y);
    hasSegments = true;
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
    path.cubicTo(x1, y1, x2, y2, x3, y3);
    hasSegments = true;
  }

  @override
  void close() {
    if (includeClosingEdge && hasSegments) path.lineTo(start.dx, start.dy);
    finish();
    path = Path()..moveTo(start.dx, start.dy);
  }
}
