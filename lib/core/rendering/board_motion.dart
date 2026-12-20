import 'dart:math' as math;
import 'dart:ui';

import '../document/domain/board_action.dart';
import 'timeline.dart';

/// Paint the original once. Missing or ambiguous endpoints fall back to
/// the authored pose, as do explicit exit effects and editor selections.
bool paintBoardMotion(
  Canvas canvas,
  GraphicPlan layer,
  Iterable<GraphicPlan> layers,
  double time,
) {
  final g = layer.graphic;
  final route = g.route;
  if (route == null || layer.exit != null) return false;
  Rect? bounds(String id) =>
      layers.where((l) => l.graphic.id == id).singleOrNull?.graphic.rect;
  final from = bounds(route.$1), to = bounds(route.$2);
  if (from == null || to == null || from.overlaps(to)) return false;

  final art = layer.artwork;
  final progress = layer.progress(time);
  final t = progress * progress * (3 - 2 * progress);
  final lift = 4 * t * (1 - t);
  final midpoint = Offset.lerp(from.center, to.center, .5)!;
  final high = g.sourceJson[boardArrowKey] == true;
  final dockMidpoint = transferPosition(from, to, .5, above: high);
  final waypoint = Offset(midpoint.dx, g.rect.center.dy);
  final point =
      transferPosition(from, to, progress, above: high) +
      (waypoint - dockMidpoint) * lift;
  final fit = math.min(g.width / art.size.width, g.height / art.size.height);
  final scale = fit * (.36 + .52 * lift);
  canvas.save();
  canvas.translate(point.dx, point.dy);
  canvas.rotate(g.rotation);
  canvas.scale(scale);
  canvas.translate(-art.size.width / 2, -art.size.height / 2);
  art.paint(canvas, usePreviewCache: false);
  canvas.restore();
  return true;
}

Offset transferPosition(
  Rect from,
  Rect to,
  double progress, {
  bool above = false,
}) {
  final forward = from.center.dx < to.center.dx;
  Offset dock(Rect r, bool right) => Offset(
    r.left + r.width * (right ? .88 : .12),
    r.top + r.height * (above ? .14 : .84),
  );
  final t = progress * progress * (3 - 2 * progress);
  return Offset.lerp(dock(from, forward), dock(to, !forward), t)!;
}
