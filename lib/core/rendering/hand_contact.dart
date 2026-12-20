import 'dart:ui';

import 'grip_track.dart';
import 'wrist_edge.dart';
import 'ink_hand_painter.dart';

const handContactKey = 'MBSketchHandContactV1';

/// The caller supplies a transparent layer containing just the current ink.
/// Destination-over uses its actual alpha, including antialiasing, to reduce
/// the hand contribution only where the two rendered silhouettes overlap.
void compositeContact(
  Canvas canvas,
  Rect viewport,
  Offset tip,
  double nibRadius,
  void Function(Canvas) draw, {
  double? wristEnd,
  bool roundNib = false,
}) {
  final nib = Rect.fromCircle(center: tip, radius: nibRadius);
  canvas.saveLayer(viewport, Paint()..blendMode = BlendMode.dstOver);
  try {
    canvas.clipRect(viewport, doAntiAlias: false);
    if (roundNib) {
      final outside = Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(viewport)
        ..addOval(nib);
      canvas.clipPath(outside, doAntiAlias: false);
    } else {
      canvas.clipRect(nib, clipOp: ClipOp.difference, doAntiAlias: false);
    }
    draw(canvas);
    if (wristEnd != null) softenWristEdge(canvas, viewport, tip, wristEnd);
  } finally {
    canvas.restore();
  }
  canvas.save();
  try {
    if (roundNib) {
      canvas.clipPath(Path()..addOval(nib), doAntiAlias: false);
    } else {
      canvas.clipRect(nib, doAntiAlias: false);
    }
    draw(canvas);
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
  void Function(Canvas) drawHand, {
  required bool croppedWrist,
}) {
  final scale = gripScale / zoom.clamp(1.0, 2.0);
  final tip = pose.point;
  final recorder = PictureRecorder();
  final local = Canvas(recorder)
    ..translate(tip.dx, tip.dy)
    ..rotate(track.angleAt(time))
    ..scale(scale)
    ..translate(-tip.dx, -tip.dy);
  drawHand(local);
  final picture = recorder.endRecording();
  try {
    final end = croppedWrist
        ? track.shape.radius * pose.scale * scale * 5
        : null;
    // Outside the feather radius the hand contributes zero alpha.
    final area = end != null && track.usesSilhouette
        ? viewport.intersect(Rect.fromCircle(center: tip, radius: end + 1))
        : viewport;
    compositeContact(
      canvas,
      area,
      tip,
      3 / zoom,
      (target) => target.drawPicture(picture),
      wristEnd: end,
      roundNib: track.predictive,
    );
  } finally {
    picture.dispose();
  }
}
