import 'dart:ui';

// Some faces put the dots in the base glyph, even joining pairs into one
// contour. A counter intersects the filled outer contour, a detached dot
// does not. Bounding boxes alone overlap on curved letters such as ت.
Path detachArabicDots(Path glyph, double em, List<Path> dots) {
  final parts = [
    for (final m in glyph.computeMetrics()) m.extractPath(0, m.length)..close(),
  ];
  if (parts.length < 2 || parts.length > 12) return glyph;
  final body = Path()..fillType = glyph.fillType;
  final detached = <Path>[];
  for (final part in parts) {
    final b = part.getBounds();
    if (b.height < em * .19 &&
        b.width < em * .29 &&
        b.shortestSide > em * .045 &&
        b.width >= b.height * .65 &&
        b.width <= b.height * 2.1 &&
        !parts.any(
          (other) =>
              other != part &&
              b.overlaps(other.getBounds()) &&
              Path.combine(
                PathOperation.intersect,
                part,
                other,
              ).computeMetrics().isNotEmpty,
        )) {
      detached.add(part);
    } else {
      body.addPath(part, Offset.zero);
    }
  }
  if (detached.isEmpty || body.getBounds().isEmpty) return glyph;
  dots.addAll(detached);
  return body;
}
