import 'dart:math' as math;

import '../../../../core/document/domain/project.dart';

// A fallback may reduce an intact generated unit by at most 20%. The rendered
// composition still needs a separate 480px readability/meaning approval. It
// never edits baked lettering, SVG data, source pixels, timing or unit order.
const directorMinimumUnitScale = .8;

({List<Graphic> graphics, double scale}) spreadIllustratedUnits(
  List<Graphic> graphics, {
  required double gutter,
}) {
  final visible = graphics.where((g) => g.visible).toList();
  if (visible.length < 2 || !gutter.isFinite || gutter <= 0) {
    return (graphics: graphics, scale: 1);
  }
  var desired = 1.0;
  for (var i = 0; i < visible.length; i++) {
    for (var j = i + 1; j < visible.length; j++) {
      final a = visible[i], b = visible[j];
      if (a.width <= 0 || a.height <= 0 || b.width <= 0 || b.height <= 0) {
        continue;
      }
      final dx = (a.rect.center.dx - b.rect.center.dx).abs();
      final dy = (a.rect.center.dy - b.rect.center.dy).abs();
      // Separation on either axis suffices. Take the largest common scale that
      // opens the requested gutters while retaining every semantic centre.
      desired = math.min(
        desired,
        math.max(
          (dx - gutter) * 2 / (a.width + b.width),
          (dy - gutter) * 2 / (a.height + b.height),
        ),
      );
    }
  }
  final scale = desired.clamp(directorMinimumUnitScale, 1.0);
  if (scale == 1) return (graphics: graphics, scale: 1);
  return (
    scale: scale,
    graphics: List.unmodifiable([
      for (final graphic in graphics)
        if (!graphic.visible)
          graphic
        else
          graphic.copyWith(
            x: graphic.rect.center.dx - graphic.width * scale / 2,
            y: graphic.rect.center.dy - graphic.height * scale / 2,
            width: graphic.width * scale,
            height: graphic.height * scale,
          ),
    ]),
  );
}
