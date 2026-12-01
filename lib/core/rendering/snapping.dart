import 'dart:ui';

import '../document/domain/project.dart';
import 'graphic_transform.dart';

class SnapResult {
  const SnapResult(this.delta, this.x, this.y);
  final Offset delta;
  final double? x, y;
}

SnapResult snapSelection(
  Scene scene,
  Set<String> selected,
  Size board,
  Offset delta,
  double zoom, {
  SnapTargets? cachedTargets,
}) {
  final moving = scene.graphics
      .where((g) => selected.contains(g.id) && !g.locked)
      .toList();
  if (moving.isEmpty) return SnapResult(delta, null, null);
  final bounds = moving
      .map((g) => graphicBounds(g, shift: delta))
      .reduce((a, b) => a.expandToInclude(b));
  final targets = cachedTargets ?? SnapTargets(scene, selected, board);
  final xs = targets.xs, ys = targets.ys;
  (double, double?) closest(List<double> edges, List<double> targets) {
    var best = 8 / zoom.clamp(.01, 100), correction = 0.0;
    double? guide;
    for (final target in targets) {
      for (final edge in edges) {
        final d = target - edge;
        if (d.abs() < best) {
          best = d.abs();
          correction = d;
          guide = target;
        }
      }
    }
    return (correction, guide);
  }

  final x = closest([bounds.left, bounds.center.dx, bounds.right], xs),
      y = closest([bounds.top, bounds.center.dy, bounds.bottom], ys);
  return SnapResult(delta + Offset(x.$1, y.$1), x.$2, y.$2);
}

/// Gesture-owned targets. Retains only coordinates, never scenes or artwork.
class SnapTargets {
  SnapTargets(Scene scene, Set<String> selected, Size board) {
    final xs = [0.0, board.width / 2, board.width],
        ys = [0.0, board.height / 2, board.height];
    for (final g in scene.graphics.where(
      (g) => g.visible && !selected.contains(g.id),
    )) {
      final bounds = graphicBounds(g);
      xs.addAll([bounds.left, bounds.center.dx, bounds.right]);
      ys.addAll([bounds.top, bounds.center.dy, bounds.bottom]);
    }
    this.xs = List.unmodifiable(xs);
    this.ys = List.unmodifiable(ys);
  }
  late final List<double> xs, ys;
}

/// Tracks pointer motion independently of the position corrected by snapping.
/// Without this remainder, repeated small moves can stick to a guide forever.
/// This is transient gesture state; it is never stored in a project.
class SelectionDrag {
  Offset _remainder = Offset.zero;

  SnapTargets? _targets;

  void reset() {
    _remainder = Offset.zero;
    _targets = null;
  }

  SnapResult update(
    Scene scene,
    Set<String> selected,
    Size board,
    Offset pointerDelta,
    double zoom, {
    required bool snapping,
  }) {
    final desired = pointerDelta + _remainder;
    final result = snapping
        ? snapSelection(
            scene,
            selected,
            board,
            desired,
            zoom,
            cachedTargets: _targets ??= SnapTargets(scene, selected, board),
          )
        : SnapResult(desired, null, null);
    _remainder = desired - result.delta;
    return result;
  }
}
