part of 'hand_clearance.dart';

/// Keep the tip opaque. Fade the whole grip towards the wrist instead of
/// punching a separate hole in it for each overlapping illustration.
void paintClearHand(
  Canvas canvas,
  Size size,
  double zoom,
  InkHandPose pose,
  Iterable<GraphicPlan> layers,
  double time,
  void Function() drawHand, {
  GripTrack? track,
  Rect? viewport,
}) {
  final tip = pose.point;
  final reach = size.shortestSide * .84 / zoom;
  final (:angle, :scale, :risk, :free) = handPlacement(
    size,
    zoom,
    pose,
    layers,
    time,
    track: track,
    viewport: viewport,
  );
  final board = Offset.zero & size;
  if (risk > 0) canvas.saveLayer(board, Paint());
  try {
    canvas.save();
    try {
      canvas.translate(tip.dx, tip.dy);
      canvas.rotate(angle);
      canvas.scale(scale);
      canvas.translate(-tip.dx, -tip.dy);
      drawHand();
    } finally {
      canvas.restore();
    }
    if (risk > 0) {
      final fade = Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = Gradient.radial(
          tip,
          track == null ? math.max(free, reach * .21) : free,
          [
            const Color(0xffffffff),
            const Color(0xffffffff),
            Color.fromRGBO(
              255,
              255,
              255,
              1 - (track == null ? 0.82 : 0.88) * risk,
            ),
          ],
          track == null ? const [0, .21, 1] : const [0, .32, 1],
        );
      canvas.drawRect(board, fade);
      if (track != null) {
        // Hide a cropped sprite edge when the wrist turns into the frame.
        final end = track.shape.radius * pose.scale * scale * 5;
        softenWristEdge(canvas, board, tip, end);
      }
    }
  } finally {
    if (risk > 0) canvas.restore();
  }
}
