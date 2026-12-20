import 'dart:ui';

import 'package:flutter/rendering.dart' show Matrix4;

import 'artwork_placement.dart';
import 'color_sweep.dart';
import 'timeline.dart';

const traceOwnerKey = 'FlutterTraceOwnerV1';
const traceFinishKey = 'FlutterTraceFinishV1';
const colorSweepKey = 'FlutterColorSweepV1';

bool usesColorSweep(GraphicPlan plan) =>
    plan.graphic.sourceJson[colorSweepKey] == true &&
    plan.graphic.sourceJson[traceFinishKey] == true;

/// Hiding or removing the original leaves all editable strokes visible.
GraphicPlan? _finishFor(GraphicPlan layer, Iterable<GraphicPlan> layers) {
  final owner = layer.graphic.sourceJson[traceOwnerKey];
  if (owner is! String) return null;
  for (final finish in layers) {
    if (finish.graphic.id == owner &&
        finish.graphic.sourceJson[traceFinishKey] == true) {
      return finish;
    }
  }
  return null;
}

/// Settle both the guides and the original together for subpixel residue.
/// This preserves the antialiased rim of rotated finishes at the endpoint.
double paintProgress(GraphicPlan layer, double time) {
  final raw = layer.progress(time);
  final p = layer.objectColor?.schedule?.progress(time, raw) ?? raw;
  if (layer.objectColor != null &&
      (1 - p) * layer.artwork.size.longestSide < .001) {
    return 1;
  }
  return p;
}

double guideProgress(
  GraphicPlan layer,
  Iterable<GraphicPlan> layers,
  double time,
) {
  final p = paintProgress(layer, time);
  if (p <= 0 || p >= 1 || layer.graphic.sourceJson[traceOwnerKey] == null) {
    return p;
  }
  final schedule = _finishFor(layer, layers)?.objectColor?.schedule;
  return schedule?.ink(layer.graphic.id, p) ?? p;
}

double guideOpacity(
  GraphicPlan layer,
  Iterable<GraphicPlan> layers,
  double time,
  bool settled,
) {
  final finish = _finishFor(layer, layers);
  if (finish == null) return 1;
  return settled ? 0 : 1 - paintProgress(finish, time);
}

/// Reuse one scene-space cutout across all child guides for this frame.
/// Guides remain visible ahead of the pen, even over transparent originals.
class GuideClips {
  final _masks = <GraphicPlan, Path>{};

  void save(
    Canvas canvas,
    GraphicPlan layer,
    Iterable<GraphicPlan> layers,
    double alpha,
  ) {
    final finish = _finishFor(layer, layers)!;
    if (!usesColorSweep(finish)) {
      canvas.saveLayer(
        null,
        Paint()..color = const Color(0xffffffff).withValues(alpha: alpha),
      );
      return;
    }
    final mask = _masks.putIfAbsent(finish, () {
      final g = finish.graphic;
      final center = g.rect.center;
      final placement = placedArtwork(g, finish.artwork.size);
      final origin = g.rect.topLeft + placement.offset - center;
      final transform = Matrix4.identity()
        ..translateByDouble(center.dx, center.dy, 0, 1)
        ..rotateZ(g.rotation)
        ..translateByDouble(origin.dx, origin.dy, 0, 1);
      if (finish.objectColor != null) {
        transform.scaleByDouble(placement.scale, placement.scale, 1, 1);
      }
      final sweep =
          finish.objectColor ??
          ColorSweep(
            placement.size,
            finish.voiceClock?.active ?? finish.duration,
          );
      return Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(canvas.getLocalClipBounds().inflate(1))
        ..addPath(
          sweep.at(1 - alpha).mask,
          Offset.zero,
          matrix4: transform.storage,
        );
    });
    canvas.save();
    canvas.clipPath(mask, doAntiAlias: false);
  }
}
