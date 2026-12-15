import 'dart:math' as math;
import 'dart:ui';

/// Positive-winding polygons form one filled union, avoiding opacity seams.
/// A skipped zero-length edge forces a radius-limited miter (WPF DoCorner).
String? wpfStraightStrokeOutline(
  List<Offset> source,
  double width, {
  required bool bevel,
  double miterLimit = 1,
  bool closed = false,
  bool roundJoins = false,
  bool squareCaps = false,
  bool roundCaps = false,
}) {
  final points = <Offset>[];
  final repeated = <bool>[];
  for (final p in source) {
    if (points.isNotEmpty && points.last == p) {
      repeated[repeated.length - 1] = true;
    } else {
      points.add(p);
      repeated.add(false);
    }
  }
  if (closed && points.length > 1 && points.first == points.last) {
    repeated[0] = repeated[0] || repeated.last;
    points.removeLast();
    repeated.removeLast();
  }
  if (points.length < (closed ? 3 : 2)) return null;
  final r = width / 2;
  final directions = <Offset>[];
  for (var i = 0; i < points.length - (closed ? 0 : 1); i++) {
    final d = points[(i + 1) % points.length] - points[i];
    if (d.distance < 1e-8) return null;
    directions.add(d / d.distance);
  }
  final out = StringBuffer();
  void polygon(List<Offset> p) {
    var area = 0.0;
    for (var i = 0; i < p.length; i++) {
      final a = p[i], b = p[(i + 1) % p.length];
      area += a.dx * b.dy - a.dy * b.dx;
    }
    if (area < 0) p = p.reversed.toList();
    out.write('M${p.first.dx} ${p.first.dy}');
    for (final v in p.skip(1)) {
      out.write('L${v.dx} ${v.dy}');
    }
    out.write('Z');
  }

  for (var i = 0; i < directions.length; i++) {
    final d = directions[i];
    final a =
        points[i] - (!closed && squareCaps && i == 0 ? d * r : Offset.zero);
    final b =
        points[(i + 1) % points.length] +
        (!closed && squareCaps && i == directions.length - 1
            ? d * r
            : Offset.zero);
    final n = Offset(-d.dy, d.dx) * r;
    polygon([a + n, b + n, b - n, a - n]);
  }
  for (var i = closed ? 0 : 1; i < points.length - (closed ? 0 : 1); i++) {
    final a = directions[(i - 1 + directions.length) % directions.length],
        b = directions[i];
    final cross = a.dx * b.dy - a.dy * b.dx;
    final dot = a.dx * b.dx + a.dy * b.dy;
    // U-turns need WPF's separate 180-degree treatment. Keep existing fallback.
    if (dot < -0.999999) return null;
    if (cross.abs() < 1e-10) continue;
    final side = cross > 0 ? -1.0 : 1.0;
    final n1 = Offset(-a.dy, a.dx) * (side * r);
    final n2 = Offset(-b.dy, b.dx) * (side * r);
    final c = points[i];
    if (roundJoins && !repeated[i]) {
      final first = cross > 0 ? n1 : n2;
      final last = cross > 0 ? n2 : n1;
      var angle = math.atan2(first.dy, first.dx);
      var sweep = math.atan2(last.dy, last.dx) - angle;
      if (sweep < 0) sweep += 2 * math.pi;
      final count = (sweep / (math.pi / 2)).ceil().clamp(1, 2);
      final step = sweep / count;
      out.write('M${c.dx} ${c.dy}L${c.dx + first.dx} ${c.dy + first.dy}');
      for (var j = 0; j < count; j++) {
        final next = angle + step, k = 4 / 3 * math.tan(step / 4);
        final from = c + Offset(math.cos(angle), math.sin(angle)) * r;
        final to = c + Offset(math.cos(next), math.sin(next)) * r;
        final cp1 = from + Offset(-math.sin(angle), math.cos(angle)) * (r * k);
        final cp2 = to - Offset(-math.sin(next), math.cos(next)) * (r * k);
        out.write('C${cp1.dx} ${cp1.dy} ${cp2.dx} ${cp2.dy} ${to.dx} ${to.dy}');
        angle = next;
      }
      out.write('Z');
    } else if (bevel && !repeated[i]) {
      polygon([c, c + n1, c + n2]);
    } else {
      final sum = n1 + n2;
      final bisector = sum / sum.distance;
      final apex = sum / (1 + dot);
      final startProjection = n1.dx * bisector.dx + n1.dy * bisector.dy;
      final apexProjection = apex.distance;
      final t =
          ((r * (repeated[i] ? 1 : miterLimit) - startProjection) /
                  math.max(1e-15, apexProjection - startProjection))
              .clamp(0.0, 1.0);
      polygon([
        c,
        c + n1,
        c + n1 + (apex - n1) * t,
        c + n2 + (apex - n2) * t,
        c + n2,
      ]);
    }
  }
  if (roundCaps && !closed) {
    // WPF DoRoundCap uses two quarter Beziers aligned to the segment tangent,
    // not an axis-aligned SVG circle (their extrema differ slightly).
    const k = 0.5522847498307933984;
    for (final (p, direction) in [
      (points.first, -directions.first),
      (points.last, directions.last),
    ]) {
      final along = direction * r;
      final across = Offset(-direction.dy, direction.dx) * r;
      final start = p - across, end = p + across, mid = p + along;
      final c1 = start + along * k, c2 = mid - across * k;
      final c3 = mid + across * k, c4 = end + along * k;
      out.write(
        'M${start.dx} ${start.dy}'
        'C${c1.dx} ${c1.dy} ${c2.dx} ${c2.dy} ${mid.dx} ${mid.dy}'
        'C${c3.dx} ${c3.dy} ${c4.dx} ${c4.dy} ${end.dx} ${end.dy}Z',
      );
    }
  }
  return out.toString();
}
