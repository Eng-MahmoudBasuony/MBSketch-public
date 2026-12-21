import 'dart:ui';

import '../artwork_placement.dart';
import '../timeline.dart';

/// Convert centerline samples using the exact fit used by the layer painter.
final class InkGeometry {
  InkGeometry(this.layer) {
    final g = layer.graphic;
    final fit = placedArtwork(g, layer.artwork.size);
    scale = fit.scale;
    origin = g.rect.topLeft + fit.offset;
    bounds = origin & fit.size;
  }
  final GraphicPlan layer;
  late final Offset origin;
  late final double scale;
  late final Rect bounds;
  List<PathMetric> get lines => layer.artwork.metrics;
  Offset point(PathMetric path, double t) =>
      origin + path.getTangentForOffset(path.length * t)!.position * scale;

  void paint(Canvas canvas, Offset shift) {
    final p = origin + shift;
    canvas.save();
    canvas.translate(p.dx, p.dy);
    canvas.scale(scale);
    layer.artwork.paint(canvas, usePreviewCache: false);
    canvas.restore();
  }
}

double ease(double value) {
  final t = value.clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

typedef MotionDraw = void Function(Canvas canvas, double progress);
