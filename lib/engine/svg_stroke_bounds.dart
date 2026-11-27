import 'dart:math' as math;
import 'dart:ui';

import 'svg_path_bounds.dart';
import 'svg_line_bounds.dart';

import 'package:path_parsing/path_parsing.dart';
import 'package:vector_math/vector_math_64.dart';

/// Painted bounds for SVG strokes after their affine transform.
///
/// Conservatively expands the analytic centreline bounds when path data is available by the affine pen
/// support, adding outer miters and square endpoint corners. This avoids
/// cropping paint; it is not an exact WPF GetRenderBounds implementation.
/// Only undashed strokes are supported by the caller.
Rect? svgStrokeBounds({
  required Path path,
  required Matrix4 transform,
  required double width,
  required String cap,
  required String join,
  required double miterLimit,
  String? pathData,
  List<Offset>? polyline,
  bool closed = false,
  bool nonScaling = false,
  bool allowZeroArea = false,
}) {
  if (!width.isFinite ||
      width <= 0 ||
      !const {'butt', 'round', 'square'}.contains(cap) ||
      !const {'miter', 'round', 'bevel'}.contains(join)) {
    return null;
  }
  // Keep legacy framing for zero-area figures (including separate horizontal
  // or vertical contours); their placement is covered by existing export tests.
  if (!allowZeroArea &&
      path.computeMetrics().any(
        (metric) => metric.extractPath(0, metric.length).getBounds().isEmpty,
      )) {
    return null;
  }
  final world = path.transform(transform.storage);
  final geometry = pathData == null
      ? world.getBounds()
      : svgPathBounds(pathData, transform) ?? world.getBounds();
  if (!geometry.left.isFinite ||
      !geometry.top.isFinite ||
      !geometry.right.isFinite ||
      !geometry.bottom.isFinite) {
    return null;
  }
  final radius = width / 2;
  final supportX = nonScaling
      ? radius
      : radius *
            math.sqrt(_sq(transform.entry(0, 0)) + _sq(transform.entry(0, 1)));
  final supportY = nonScaling
      ? radius
      : radius *
            math.sqrt(_sq(transform.entry(1, 0)) + _sq(transform.entry(1, 1)));
  var bounds = Rect.fromLTRB(
    geometry.left - supportX,
    geometry.top - supportY,
    geometry.right + supportX,
    geometry.bottom + supportY,
  );

  final figures = polyline != null
      ? [_StrokeFigure.fromPolyline(polyline, closed: closed)]
      : pathData != null
      ? _tracePath(pathData)
      : const <_StrokeFigure>[];
  // For straight bevel/miter paths, segment rectangles already contain the
  // bevel triangles. A round pen box would add nonexistent corner area.
  final straight =
      polyline != null ||
      (pathData != null && !RegExp('[cCsSqQtTaA]').hasMatch(pathData));
  if (straight && join != 'round') {
    Rect? segments;
    for (final figure in figures) {
      final nodes = figure.nodes;
      final edges = figure.closed ? nodes.length : nodes.length - 1;
      for (var i = 0; i < edges; i++) {
        final a = nodes[i].point, b = nodes[(i + 1) % nodes.length].point;
        final piece = svgLineBounds(
          nonScaling ? _point(transform, a) : a,
          nonScaling ? _point(transform, b) : b,
          width,
          'butt',
          nonScaling ? Matrix4.identity() : transform,
        );
        if (piece != null) segments = segments?.expandToInclude(piece) ?? piece;
      }
      if (!figure.closed && cap == 'round' && nodes.isNotEmpty) {
        for (final node in [nodes.first, nodes.last]) {
          final p = _point(transform, node.point);
          final circle = Rect.fromLTRB(
            p.dx - supportX,
            p.dy - supportY,
            p.dx + supportX,
            p.dy + supportY,
          );
          segments = segments?.expandToInclude(circle) ?? circle;
        }
      }
    }
    if (segments != null) bounds = segments;
  }
  for (final figure in figures) {
    if (figure.nodes.length < 2) continue;
    if (!figure.closed && cap == 'square') {
      bounds = _includeSquareCap(
        bounds,
        figure.nodes.first.point,
        figure.nodes.first.outgoing,
        radius,
        transform,
        nonScaling: nonScaling,
        atStart: true,
      );
      bounds = _includeSquareCap(
        bounds,
        figure.nodes.last.point,
        figure.nodes.last.incoming,
        radius,
        transform,
        nonScaling: nonScaling,
      );
    }
    if (join != 'miter') continue;
    for (final node in figure.joinNodes) {
      final incoming = node.incoming;
      final outgoing = node.outgoing;
      if (incoming == null || outgoing == null) continue;
      final p = nonScaling ? _point(transform, node.point) : node.point;
      final a = nonScaling ? _vector(transform, incoming) : incoming;
      final b = nonScaling ? _vector(transform, outgoing) : outgoing;
      final miter = _miterPoint(p, a, b, radius, miterLimit);
      if (miter == null) continue;
      final paintedPoint = nonScaling ? miter : _point(transform, miter);
      bounds = bounds.expandToInclude(
        Rect.fromLTWH(paintedPoint.dx, paintedPoint.dy, 0, 0),
      );
    }
  }
  return bounds;
}

/// vector_graphics_compiler 1.3.0 transforms contours first and scales the
/// settled pen by mean axis magnitude. Keep that envelope as well as the
/// affine envelope: their corner geometry can differ under shear/nonuniform
/// scale. This is derived from the pinned compiler's scaleStrokeWidth method.
double svgSettledStrokeWidth(double width, Matrix4 matrix) {
  if (matrix.entry(0, 0) == 1 && matrix.entry(1, 1) == 1) return width;
  final x = math.sqrt(_sq(matrix.entry(0, 0)) + _sq(matrix.entry(0, 1)));
  final y = math.sqrt(_sq(matrix.entry(1, 0)) + _sq(matrix.entry(1, 1)));
  return width * (x + y) / 2;
}

double _sq(double value) => value * value;

Offset _point(Matrix4 matrix, Offset point) => Offset(
  matrix.entry(0, 0) * point.dx +
      matrix.entry(0, 1) * point.dy +
      matrix.entry(0, 3),
  matrix.entry(1, 0) * point.dx +
      matrix.entry(1, 1) * point.dy +
      matrix.entry(1, 3),
);

Offset _vector(Matrix4 matrix, Offset vector) => Offset(
  matrix.entry(0, 0) * vector.dx + matrix.entry(0, 1) * vector.dy,
  matrix.entry(1, 0) * vector.dx + matrix.entry(1, 1) * vector.dy,
);

Offset? _unit(Offset? vector) {
  if (vector == null || vector.distance <= 1e-12) return null;
  return vector / vector.distance;
}

Offset? _miterPoint(
  Offset point,
  Offset incoming,
  Offset outgoing,
  double radius,
  double limit,
) {
  final a = _unit(incoming), b = _unit(outgoing);
  if (a == null || b == null) return null;
  final cross = a.dx * b.dy - a.dy * b.dx;
  if (cross.abs() <= 1e-12) return null;
  // The outside of a left turn is on the right, and vice versa.
  final side = cross > 0 ? -1.0 : 1.0;
  final n1 = Offset(-a.dy, a.dx) * side;
  final n2 = Offset(-b.dy, b.dx) * side;
  final bisector = _unit(n1 + n2);
  if (bisector == null) return null;
  final denominator = bisector.dx * n1.dx + bisector.dy * n1.dy;
  if (denominator.abs() <= 1e-12) return null;
  final distance = radius / denominator.abs();
  // SVG's ratio is measured in units of the half stroke width.
  if (!limit.isFinite || limit < 1 || distance / radius > limit + 1e-10) {
    return null;
  }
  return point + bisector * distance;
}

Rect _includeSquareCap(
  Rect bounds,
  Offset point,
  Offset? tangent,
  double radius,
  Matrix4 transform, {
  bool nonScaling = false,
  bool atStart = false,
}) {
  var direction = _unit(tangent);
  if (direction == null) return bounds;
  var centre = point;
  if (nonScaling) {
    centre = _point(transform, point);
    direction = _unit(_vector(transform, direction));
    if (direction == null) return bounds;
  }
  if (atStart) direction = -direction;
  final normal = Offset(-direction.dy, direction.dx);
  for (final sign in const [-1.0, 1.0]) {
    var corner = centre + (direction + normal * sign) * radius;
    if (!nonScaling) corner = _point(transform, corner);
    bounds = bounds.expandToInclude(Rect.fromLTWH(corner.dx, corner.dy, 0, 0));
  }
  return bounds;
}

List<_StrokeFigure> _tracePath(String data) {
  final proxy = _TraceProxy();
  final normalizer = SvgPathNormalizer();
  for (final segment in SvgPathStringSource(data).parseSegments()) {
    normalizer.emitSegment(segment, proxy);
  }
  proxy.finish();
  return proxy.figures;
}

class _StrokeNode {
  _StrokeNode(this.point, {this.incoming, this.outgoing});
  final Offset point;
  Offset? incoming;
  Offset? outgoing;
}

class _StrokeFigure {
  _StrokeFigure(this.nodes, {required this.closed});

  factory _StrokeFigure.fromPolyline(
    List<Offset> points, {
    required bool closed,
  }) {
    final distinct = <Offset>[];
    for (final point in points) {
      if (distinct.isEmpty || point != distinct.last) distinct.add(point);
    }
    if (closed && distinct.length > 1 && distinct.first == distinct.last) {
      distinct.removeLast();
    }
    final nodes = distinct.map(_StrokeNode.new).toList();
    for (var index = 0; index + 1 < nodes.length; index++) {
      final tangent = nodes[index + 1].point - nodes[index].point;
      nodes[index].outgoing = tangent;
      nodes[index + 1].incoming = tangent;
    }
    if (closed && nodes.length > 2) {
      final tangent = nodes.first.point - nodes.last.point;
      nodes.last.outgoing = tangent;
      nodes.first.incoming = tangent;
    }
    return _StrokeFigure(nodes, closed: closed);
  }

  final List<_StrokeNode> nodes;
  final bool closed;

  Iterable<_StrokeNode> get joinNodes sync* {
    if (nodes.length < 2) return;
    final start = closed ? 0 : 1;
    final end = closed ? nodes.length : nodes.length - 1;
    for (var index = start; index < end; index++) {
      yield nodes[index];
    }
  }
}

class _TraceProxy extends PathProxy {
  final figures = <_StrokeFigure>[];
  List<_StrokeNode>? _nodes;
  Offset _current = Offset.zero;

  void finish() => _commit(false);

  void _commit(bool closed) {
    final nodes = _nodes;
    if (nodes != null && nodes.length > 1) {
      if (closed) {
        if ((nodes.first.point - nodes.last.point).distance <= 1e-12) {
          nodes.first.incoming = nodes.last.incoming;
          nodes.removeLast();
        } else {
          final tangent = nodes.first.point - nodes.last.point;
          nodes.last.outgoing = tangent;
          nodes.first.incoming = tangent;
        }
      }
      figures.add(_StrokeFigure(nodes, closed: closed));
    }
    _nodes = null;
  }

  @override
  void moveTo(double x, double y) {
    _commit(false);
    _current = Offset(x, y);
    _nodes = [_StrokeNode(_current)];
  }

  @override
  void lineTo(double x, double y) {
    final next = Offset(x, y);
    final tangent = next - _current;
    if (tangent == Offset.zero) return;
    _nodes ??= [_StrokeNode(_current)];
    _nodes!.last.outgoing = tangent;
    _nodes!.add(_StrokeNode(next, incoming: tangent));
    _current = next;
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
    final control1 = Offset(x1, y1);
    final control2 = Offset(x2, y2);
    final next = Offset(x3, y3);
    if (control1 == _current && control2 == _current && next == _current) {
      return;
    }
    final outgoing = _firstVector([
      control1 - _current,
      control2 - _current,
      next - _current,
    ]);
    final incoming = _firstVector([
      next - control2,
      next - control1,
      next - _current,
    ]);
    _nodes ??= [_StrokeNode(_current)];
    _nodes!.last.outgoing = outgoing;
    _nodes!.add(_StrokeNode(next, incoming: incoming));
    _current = next;
  }

  @override
  void close() {
    final start = _nodes?.first.point;
    _commit(true);
    if (start != null) _current = start;
  }

  Offset _firstVector(List<Offset> candidates) => candidates.firstWhere(
    (candidate) => candidate.distance > 1e-12,
    orElse: () => Offset.zero,
  );
}
