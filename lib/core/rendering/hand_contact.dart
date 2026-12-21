import 'dart:ui';

import 'grip_track.dart';
import 'ink_hand_painter.dart';
import 'wrist_edge.dart';

const handContactKey = 'MBSketchHandContactV1';

/// The hand is a foreground object. Only transparent gaps reveal the board.
/// Isolate the wrist mask so it cannot erase underlying ink.
void compositeContact(
  Canvas canvas,
  Rect viewport,
  Offset tip,
  void Function(Canvas) draw, {
  double? wristEnd,
}) {
  if (wristEnd == null) {
    canvas.save();
  } else {
    canvas.saveLayer(viewport, Paint());
  }
  try {
    canvas.clipRect(viewport, doAntiAlias: false);
    draw(canvas);
    if (wristEnd != null) softenWristEdge(canvas, viewport, tip, wristEnd);
  } finally {
    canvas.restore();
  }
}

void paintContactHand(
  Canvas canvas,
  Rect viewport,
  GripTrack track,
  double zoom,
  double time,
  InkHandPose pose,
  void Function(Canvas, InkHandPose) drawHand, {
  required bool croppedWrist,
  double turn = 0,
}) {
  final scale = gripScale / zoom.clamp(1.0, 2.0);
  final tip = pose.point;
  final end = croppedWrist ? track.shape.radius * pose.scale * scale * 5 : null;
  final area = end == null
      ? viewport
      : viewport.intersect(Rect.fromCircle(center: tip, radius: end + 1));
  if (area.isEmpty) return;
  compositeContact(canvas, area, tip, (target) {
    target.save();
    try {
      target.translate(tip.dx, tip.dy);
      target.rotate(track.angleAt(time) + turn);
      target.scale(scale);
      target.translate(-tip.dx, -tip.dy);
      final weight = track.writingWeight(time);
      drawHand(
        target,
        weight > 0
            ? InkHandPose(
                pose.point,
                pose.scale,
                pose.wrist,
                pose.joints,
                weight,
              )
            : pose,
      );
    } finally {
      target.restore();
    }
  }, wristEnd: end);
}
