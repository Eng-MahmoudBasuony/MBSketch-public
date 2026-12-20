import 'dart:ui';

/// Soften the hard end of the photographed forearm on an isolated hand layer.
void softenWristEdge(Canvas canvas, Rect bounds, Offset tip, double end) {
  final fade = Paint()
    ..blendMode = BlendMode.dstIn
    ..shader = Gradient.radial(
      tip,
      end,
      const [Color(0xffffffff), Color(0xffffffff), Color(0x00000000)],
      const [0, .78, 1],
    );
  canvas.drawRect(bounds, fade);
}
