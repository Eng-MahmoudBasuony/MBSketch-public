import 'dart:ui';

/// Contours are normalized to the element crop, with disjoint loops allowed.
/// They clip original pixels; they never redraw or invent occluded artwork.
List<List<Offset>> readCutoutContours(Object? value) {
  if (value == null) return const [];
  if (value is! List || value.length > 64) {
    throw const FormatException('Invalid cutout contours');
  }
  return List.unmodifiable(
    value.map((loop) {
      if (loop is! List || loop.length < 3 || loop.length > 256) {
        throw const FormatException('Invalid cutout contour');
      }
      final points = List<Offset>.unmodifiable(
        loop.map((p) {
          if (p is! List ||
              p.length != 2 ||
              p.any((v) => v is! num || !v.isFinite || v < 0 || v > 1)) {
            throw const FormatException('Invalid cutout point');
          }
          return Offset((p[0] as num).toDouble(), (p[1] as num).toDouble());
        }),
      );
      if (!hasCutoutArea(points)) {
        throw const FormatException('Empty cutout contour');
      }
      return points;
    }),
  );
}

bool hasCutoutArea(List<Offset> points) {
  if (points.length < 3) return false;
  var area = 0.0;
  for (var i = 0; i < points.length; i++) {
    final a = points[i], b = points[(i + 1) % points.length];
    area += a.dx * b.dy - b.dx * a.dy;
  }
  return area.abs() > 1e-10;
}

List<List<List<double>>> cutoutJson(List<List<Offset>> contours) => [
  for (final loop in contours)
    [
      for (final p in loop) [p.dx, p.dy],
    ],
];

Path cutoutPath(List<List<Offset>> contours, Size size) {
  // Consistent winding makes separately drawn loops additive even when the
  // user traced one clockwise and another counter-clockwise.
  final path = Path();
  for (final loop in contours) {
    var area = 0.0;
    for (var i = 0; i < loop.length; i++) {
      final a = loop[i], b = loop[(i + 1) % loop.length];
      area += a.dx * b.dy - b.dx * a.dy;
    }
    final points = area < 0 ? loop.reversed : loop;
    path.addPolygon([
      for (final p in points) Offset(p.dx * size.width, p.dy * size.height),
    ], true);
  }
  return path;
}
