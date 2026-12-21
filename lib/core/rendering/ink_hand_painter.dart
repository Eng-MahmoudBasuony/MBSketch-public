import 'dart:ui';

import '../document/domain/drawing_hands.dart';
import '../document/domain/project.dart';
import 'artwork.dart';
import 'hand_rig.dart';
import 'joint_painter.dart';
import 'wrist_motion.dart';

/// Endpoint resolved while revealing the same paths that painted the ink.
class InkHandPose {
  const InkHandPose(
    this.point,
    this.scale, [
    this.wrist = restingWrist,
    this.joints,
    this.grip = 0,
  ]);
  InkHandPose.animated(
    Offset point,
    double scale,
    ({WristPose wrist, JointPose? joints}) motion,
  ) : this(point, scale, motion.wrist, motion.joints);
  final double grip;
  bool get writing => grip > 0;
  final JointPose? joints;
  final WristPose wrist;
  final Offset point;
  final double scale;
}

void paintInkHand(
  Canvas canvas,
  ArtworkStore store,
  ProjectSettings settings,
  InkHandPose pose,
) {
  if (settings.hand == 4) return;
  final custom = settings.hand == 5;
  final image = custom
      ? store.customHands[settings.customHand]
      : store.hands[settings.hand];
  if (image == null) return;
  final dimensions = custom
      ? store.customHandSizes[settings.customHand]
      : store.handSizes[settings.hand];
  final source = Size(image.width.toDouble(), image.height.toDouble());
  final logical = dimensions ?? source;
  final handIndex = settings.hand - 6;
  final hand = handIndex >= 0 && handIndex < additionalHands.length
      ? additionalHands[handIndex]
      : null;
  final rotated = hand != null && hand.rotation != 0;
  final Rect target;
  if (custom) {
    target = settings.customHandPlacement.placement(
      pose.point,
      logical,
      pose.scale,
    );
  } else if (hand != null) {
    target = hand.placement(
      rotated ? Offset.zero : pose.point,
      displaySize: logical * pose.scale,
    );
  } else {
    target = pose.point & (logical * pose.scale);
  }
  final wrist = pose.wrist;
  final moving = wrist != restingWrist;
  if (moving) {
    canvas.save();
    canvas.translate(pose.point.dx, pose.point.dy);
    canvas.rotate(wrist.angle);
    canvas.scale(1 + wrist.tilt, 1 - wrist.tilt);
    canvas.translate(-pose.point.dx, -pose.point.dy);
  }
  if (rotated) {
    canvas.save();
    canvas.translate(pose.point.dx, pose.point.dy);
    canvas.rotate(hand.rotation);
  }
  try {
    final joints = pose.joints;
    final writing = pose.writing && settings.hand < 4;
    final rig = joints == null && !writing
        ? null
        : custom
        ? HandRig.imported(settings.customHandPlacement, source)
        : HandRig.resolve(settings.hand, source);
    if (rig != null) {
      paintJoints(
        canvas,
        image,
        target,
        joints,
        rig,
        grip: writing ? pose.grip : 0,
      );
      return;
    }
    canvas.drawImageRect(
      image,
      Offset.zero & source,
      target,
      // Mipmapped filtering avoids texture shimmer during minification.
      Paint()..filterQuality = FilterQuality.medium,
    );
  } finally {
    if (rotated) canvas.restore();
    if (moving) canvas.restore();
  }
}
