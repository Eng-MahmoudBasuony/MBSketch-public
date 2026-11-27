import 'dart:ui';

/// Cubic representation used by WPF EllipseGeometry. Keep the explicit final
/// edge: original animation length excludes only an implicit closing edge.
String? svgEllipsePath(double cx, double cy, double rx, double ry) {
  if (![cx, cy, rx, ry].every((v) => v.isFinite) || rx <= 0 || ry <= 0) {
    return null;
  }
  const k = 0.5522847498307933984;
  final x = rx * k, y = ry * k;
  return 'M${cx + rx} $cy'
      'C${cx + rx} ${cy + y} ${cx + x} ${cy + ry} $cx ${cy + ry}'
      'C${cx - x} ${cy + ry} ${cx - rx} ${cy + y} ${cx - rx} $cy'
      'C${cx - rx} ${cy - y} ${cx - x} ${cy - ry} $cx ${cy - ry}'
      'C${cx + x} ${cy - ry} ${cx + rx} ${cy - y} ${cx + rx} ${cy}Z';
}

/// Offset the same four cubic ellipse segments in local coordinates before
/// affine transformation. Restricted to a simple inner offset; thick cusped
/// offsets retain the original renderer. Chord spacing bounds tessellation cost.
String? svgEllipseStrokeOutline(
  double cx,
  double cy,
  double rx,
  double ry,
  double width,
) {
  if (![cx, cy, rx, ry, width].every((v) => v.isFinite) ||
      rx <= 0 ||
      ry <= 0 ||
      width <= 0) {
    return null;
  }
  final small = rx < ry ? rx : ry, large = rx > ry ? rx : ry;
  final radius = width / 2;
  if (radius >= small * small / large) return null;
  // <= 0.5 local units between samples, capped for untrusted SVG dimensions.
  final steps = (large * 4).ceil().clamp(32, 2048);
  if (large > 512) return null;
  const k = 0.5522847498307933984;
  final controls = [
    [Offset(rx, 0), Offset(rx, ry * k), Offset(rx * k, ry), Offset(0, ry)],
    [Offset(0, ry), Offset(-rx * k, ry), Offset(-rx, ry * k), Offset(-rx, 0)],
    [
      Offset(-rx, 0),
      Offset(-rx, -ry * k),
      Offset(-rx * k, -ry),
      Offset(0, -ry),
    ],
    [Offset(0, -ry), Offset(rx * k, -ry), Offset(rx, -ry * k), Offset(rx, 0)],
  ];
  final outer = <Offset>[], inner = <Offset>[];
  for (final c in controls) {
    for (var i = 0; i < steps; i++) {
      final t = i / steps, u = 1 - t;
      final point =
          c[0] * (u * u * u) +
          c[1] * (3 * u * u * t) +
          c[2] * (3 * u * t * t) +
          c[3] * (t * t * t) +
          Offset(cx, cy);
      final tangent =
          (c[1] - c[0]) * (3 * u * u) +
          (c[2] - c[1]) * (6 * u * t) +
          (c[3] - c[2]) * (3 * t * t);
      final normal =
          Offset(tangent.dy, -tangent.dx) / tangent.distance * radius;
      outer.add(point + normal);
      inner.add(point - normal);
    }
  }
  String contour(Iterable<Offset> points) {
    final p = points.toList();
    return 'M${p.first.dx} ${p.first.dy}${p.skip(1).map((v) => 'L${v.dx} ${v.dy}').join()}Z';
  }

  return contour(outer) + contour(inner.reversed);
}
