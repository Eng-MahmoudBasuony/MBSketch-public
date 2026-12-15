part of 'renderer.dart';

/// Endpoint resolved while revealing the same paths that painted the ink.
class InkHandPose {
  const InkHandPose(this.point, this.scale);
  final Offset point;
  final double scale;
}

void _paintInkHand(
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
  if (rotated) {
    canvas.save();
    canvas.translate(pose.point.dx, pose.point.dy);
    canvas.rotate(hand.rotation);
  }
  try {
    canvas.drawImageRect(
      image,
      Offset.zero & source,
      target,
      // Mipmapped filtering avoids texture shimmer during minification.
      Paint()..filterQuality = FilterQuality.medium,
    );
  } finally {
    if (rotated) canvas.restore();
  }
}
