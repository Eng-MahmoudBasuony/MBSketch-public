import 'dart:ui';

import 'package:glyph_path/glyph_path.dart' as glyph;

/// Canonical order observed in the captured WPF Latin glyph outlines: reverse
/// contour order, start at the uppermost on-curve vertex, and explicitly
/// return to it. Preserve the glyph winding and all original curve controls.
String wpfTextPathData(glyph.TextPathResult text) {
  final out = StringBuffer();
  for (final g in text.glyphs) {
    for (final contour in g.contours.reversed) {
      Offset? endpoint(glyph.PathCommand c) => switch (c) {
        glyph.MoveTo(:final x, :final y) ||
        glyph.LineTo(:final x, :final y) ||
        glyph.QuadTo(:final x, :final y) ||
        glyph.CubicTo(:final x, :final y) => Offset(x, y),
        _ => null,
      };
      final vertices = contour.commands
          .map(endpoint)
          .whereType<Offset>()
          .toList();
      if (vertices.isEmpty) continue;
      var pivot = 0;
      for (var i = 1; i < vertices.length; i++) {
        if (vertices[i].dy > vertices[pivot].dy ||
            (vertices[i].dy == vertices[pivot].dy &&
                vertices[i].dx < vertices[pivot].dx)) {
          pivot = i;
        }
      }
      Offset start = Offset.zero, last = Offset.zero;
      for (final command in contour.rotated(pivot).commands) {
        String point(double x, double y) => '${x + g.positionX} $y';
        switch (command) {
          case glyph.MoveTo(:final x, :final y):
            start = last = Offset(x, y);
            out.write('M${point(x, y)}');
          case glyph.LineTo(:final x, :final y):
            last = Offset(x, y);
            out.write('L${point(x, y)}');
          case glyph.QuadTo(
            :final controlX,
            :final controlY,
            :final x,
            :final y,
          ):
            last = Offset(x, y);
            out.write('Q${point(controlX, controlY)} ${point(x, y)}');
          case glyph.CubicTo(
            :final control1X,
            :final control1Y,
            :final control2X,
            :final control2Y,
            :final x,
            :final y,
          ):
            last = Offset(x, y);
            out.write(
              'C${point(control1X, control1Y)} ${point(control2X, control2Y)} ${point(x, y)}',
            );
          case glyph.ClosePath():
            if (last != start) out.write('L${point(start.dx, start.dy)}');
            out.write('Z');
        }
      }
    }
  }
  return out.toString();
}
