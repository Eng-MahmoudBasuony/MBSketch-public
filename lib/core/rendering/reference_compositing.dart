import 'dart:ui';

import '../document/domain/project.dart';
import 'artwork.dart';
import 'narration_paint_order.dart';
import 'artwork_placement.dart';

/// A reference panel is underpainting for its contained reference details,
/// even when the narration draws its border later. Resolve once per scene;
/// never rewrite the user's drawing order, timing or source artwork.
List<int> referencePaintOrder(List<Graphic> graphics, List<Artwork> artworks) {
  final saved = narrationPaintOrder(graphics);
  if (saved != null) return saved;
  bool reference(int i) =>
      graphics[i].sourceJson['FlutterReferenceSource'] is Map &&
      graphics[i].sourceJson['FlutterReferenceCompositing'] != 'layerOrder' &&
      graphics[i].rotation == 0 &&
      artworks[i].contourReveal != null;

  Rect bounds(int i) {
    final g = graphics[i], art = artworks[i];
    final scale = ArtworkPlacement.fit(art.size, Size(g.width, g.height)).scale;
    return Offset(g.x, g.y) & (art.size * scale);
  }

  bool panel(int i) {
    final art = artworks[i], surface = art.contourReveal!.surface;
    if (art.size.isEmpty) return false;
    // Broad pale interior plus ink along three sides supports open frames too.
    // Small highlights, ordinary imported SVG and transparent outlines do not.
    var filled = 0;
    for (var y = 1; y < 10; y++) {
      for (var x = 1; x < 10; x++) {
        if (surface.contains(
          Offset(art.size.width * x / 10, art.size.height * y / 10),
        )) {
          filled++;
        }
      }
    }
    if (filled < 49) return false;
    final sides = <int>{};
    for (final metric in art.metrics) {
      for (var k = 0; k <= 16; k++) {
        final p = metric.getTangentForOffset(metric.length * k / 16)?.position;
        if (p == null) continue;
        if (p.dx < art.size.width * .08) sides.add(0);
        if (p.dx > art.size.width * .92) sides.add(1);
        if (p.dy < art.size.height * .08) sides.add(2);
        if (p.dy > art.size.height * .92) sides.add(3);
      }
    }
    return sides.length >= 3;
  }

  final order = <int>[];
  var runStart = 0;
  for (var i = 0; i < graphics.length; i++) {
    if (!reference(i)) {
      order.add(i);
      runStart = order.length; // Never move across manual or unrelated artwork.
      continue;
    }
    var insertion = order.length;
    final outer = bounds(i);
    for (var j = runStart; j < order.length; j++) {
      final inner = bounds(order[j]);
      if (outer.width * outer.height > inner.width * inner.height * 1.2 &&
          outer.contains(inner.topLeft) &&
          outer.contains(inner.bottomRight)) {
        insertion = j;
        break;
      }
    }
    // Most elements contain nothing earlier: avoid probing their vector masks.
    if (insertion < order.length && !panel(i)) insertion = order.length;
    order.insert(insertion, i);
  }
  return List.unmodifiable(order);
}
