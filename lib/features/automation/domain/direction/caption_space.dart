import 'dart:math' as math;
import 'dart:ui';

import '../../../../core/rendering/artwork_placement.dart';
import '../../../../core/rendering/timeline.dart';

/// Conservative disks along unfilled paths leave usable space inside
/// diagrams. Half a sample interval covers the gap between probes.
final class CaptionSpace {
  CaptionSpace(GraphicPlan layer, {this.index = -1}) {
    final g = layer.graphic;
    final art = layer.artwork;
    final fit = placedArtwork(g, art.size);
    final origin = g.rect.topLeft + fit.offset;
    bounds = origin & fit.size;
    final stroke = layer.centerlineInk;
    if (stroke == null || art.metrics.isEmpty || art.metrics.length > 64) {
      return;
    }
    for (final line in art.metrics) {
      final length = line.length * fit.scale;
      final steps = (length / 6).ceil().clamp(1, 512);
      final radius = (stroke.width * fit.scale + length / steps) / 2;
      for (var i = 0; i <= steps; i++) {
        final hit = line.getTangentForOffset(line.length * i / steps);
        if (hit == null) {
          _probes.clear();
          return;
        }
        _probes.add(
          Rect.fromCircle(
            center: origin + hit.position * fit.scale,
            radius: radius,
          ),
        );
      }
    }
  }

  // Straight paths can have a full viewBox despite having almost no height.
  Rect get inkBounds => _probes.isEmpty
      ? bounds
      : _probes.reduce((a, b) => a.expandToInclude(b));

  final int index;
  late final Rect bounds;
  final _probes = <Rect>[];
  bool crosses(Rect area) =>
      _probes.isEmpty ? bounds.overlaps(area) : _probes.any(area.overlaps);
}

/// Associate a caption with a nearby subject on its column. Wide enclosing
/// paths and narrow connectors are not reliable anchors for side labels.
Rect? captionSubject(Rect box, List<CaptionSpace> shapes) {
  Rect? best;
  var distance = double.infinity;
  for (final shape in shapes) {
    final b = shape.bounds;
    final gap = box.top - b.bottom;
    final dx = (b.center.dx - box.center.dx).abs();
    if (gap < -1 ||
        gap > box.height * 2 ||
        b.width > box.width * 1.8 ||
        b.height < box.height * .75 ||
        dx > math.min(b.width, box.width) * .45) {
      continue;
    }
    if (gap + dx < distance) {
      distance = gap + dx;
      best = b;
    }
  }
  return best;
}
