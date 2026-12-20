import 'dart:math' as math;

import 'dart:ui';

import 'ink_hand_painter.dart';
import 'grip_track.dart';
import 'grip_footprint.dart';
import 'timeline.dart';
import 'wrist_edge.dart';

part 'grip_painter.dart';

const handClearanceKey = 'MBSketchHandClearanceV1';

/// Approximate the footprint with a widening grip along the pen axis.
/// A continuous distance field avoids flipping hands or snapping between
/// poses as the pen crosses an obstacle. Distances are in board units.
double gripClearance(Offset tip, double reach, Iterable<Rect> obstacles) {
  var free = reach;
  for (final r in obstacles) {
    for (var i = 1; i <= 8; i++) {
      final d = reach * i / 8;
      final point = tip + Offset(.42 * d, .91 * d);
      final closest = Offset(
        point.dx.clamp(r.left, r.right),
        point.dy.clamp(r.top, r.bottom),
      );
      final gap = (point - closest).distance;
      final width = math.min(.22 * reach, d * .58);
      final candidate = d + math.max(0.0, gap - width) * 2;
      free = math.min(free, candidate);
    }
  }
  return free;
}

typedef HandPlacement = ({
  double angle,
  double scale,
  double risk,
  double free,
});

HandPlacement handPlacement(
  Size size,
  double zoom,
  InkHandPose pose,
  Iterable<GraphicPlan> layers,
  double time, {
  GripTrack? track,
  Rect? viewport,
}) {
  final reach = size.shortestSide * .84 / zoom;
  if (track == null) {
    final free = gripClearance(
      pose.point,
      reach,
      visibleObstacles(layers, time),
    );
    return (
      angle: .24,
      scale: .78 / zoom.clamp(1.0, 2.0),
      risk: ((reach - free) / (reach * .6)).clamp(0.0, 1.0),
      free: free,
    );
  }
  final angle = track.angleAt(time);
  final scale = gripScale / zoom.clamp(1.0, 2.0);
  final boxes = visibleObstacles(
    layers,
    time,
    viewport ?? (Offset.zero & size),
  );
  final overlap = gripConflict(
    track.shape,
    pose.point,
    angle + pose.wrist.angle,
    pose.scale * scale,
    boxes,
  );
  final risk = ((overlap - conflictThreshold) / .04).clamp(0.0, 1.0);
  // Preserve the grip up to the nearest content, even during fallback.
  var free = reach;
  if (risk > 0) {
    for (final box in boxes) {
      final p = pose.point;
      final nearest = Offset(
        p.dx.clamp(box.left, box.right),
        p.dy.clamp(box.top, box.bottom),
      );
      free = math.min(free, (nearest - p).distance);
    }
  }
  return (
    angle: angle,
    scale: scale,
    risk: risk,
    free: math.max(reach * (track.pixelAware ? .08 : .14), free),
  );
}
