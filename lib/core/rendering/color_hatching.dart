part of 'color_stroke.dart';

/// Use the principal axis of the outline, independent of the board rotation.
double _axis(List<Offset> points) {
  final center = points.reduce((a, b) => a + b) / points.length.toDouble();
  var xx = 0.0, xy = 0.0, yy = 0.0;
  for (final point in points) {
    final d = point - center;
    xx += d.dx * d.dx;
    xy += d.dx * d.dy;
    yy += d.dy * d.dy;
  }
  return .5 * math.atan2(2 * xy, xx - yy);
}

/// Each stroke is clipped twice, first to the silhouette, then to its
/// advancing brush edge. Successive strokes reverse along the long axis.
Iterable<ColorStroke> hatch(
  List<Offset> outline,
  double brush, {
  BrushProfile? style,
}) sync* {
  final angle = _axis(outline) + (style?.tilt ?? 0);
  Offset world(double x, double y) => rotateVector(Offset(x, y), angle);
  final shape = Path()..addPolygon(outline, true);
  final bounds =
      (Path()..addPolygon([
            for (final point in outline) rotateVector(point, -angle),
          ], true))
          .getBounds();
  final count = math.min(
    style?.maxPasses ?? 7,
    (bounds.height / brush).ceil().clamp(2, 7),
  );
  final height = bounds.height / count;
  for (var row = 0; row < count; row++) {
    final top = bounds.top + height * row, bottom = top + height;
    final reverse = row.isOdd != (style?.reverse ?? false);
    final direction = reverse ? -1.0 : 1.0;
    final start = reverse ? bounds.right : bounds.left;
    Path band(double x) => Path()
      ..addPolygon([
        world(start, top),
        world(x, top),
        world(x, bottom),
        world(start, bottom),
      ], true);
    final span = Path.combine(
      PathOperation.intersect,
      shape,
      band(start + direction * bounds.width),
    );
    if (span.getBounds().isEmpty) continue;
    final range = span
        .transform(Matrix4.rotationZ(-angle).storage)
        .getBounds()
        .intersect(bounds);
    final width = range.width;
    if (width <= 0) continue;
    yield ColorStroke(width, (p) {
      final x = reverse ? range.right - width * p : range.left + width * p;
      final pressure = style?.pressure(p, row);
      final bend = pressure == null ? .12 : (row.isOdd ? -.21 : .21) * pressure;
      final y = top + height * (.5 + bend * math.sin(math.pi * p));
      var tip = world(x, y);
      if (!shape.contains(tip)) {
        for (var i = 1; i <= 16; i++) {
          final candidate = world(x, top + height * (i / 17));
          if (shape.contains(candidate)) {
            tip = candidate;
            break;
          }
        }
      }
      Path edge() {
        if (pressure == null) return band(x);
        final spread =
            math.min(width, height) * p * (1 - p) * (.95 - .65 * pressure);
        final shoulder = x - direction * spread;
        final boundary = world(shoulder, top);
        final path = Path()..addPolygon([world(start, top), boundary], false);
        final control = world(x, top);
        final lower = world(x, bottom);
        final end = world(shoulder, bottom);
        final back = world(start, bottom);
        return path
          ..quadraticBezierTo(control.dx, control.dy, tip.dx, tip.dy)
          ..quadraticBezierTo(lower.dx, lower.dy, end.dx, end.dy)
          ..lineTo(back.dx, back.dy)
          ..close();
      }

      final mask = p >= 1
          ? span
          : Path.combine(PathOperation.intersect, span, edge());
      return (mask: mask, tip: tip, pressure: pressure);
    });
  }
}
