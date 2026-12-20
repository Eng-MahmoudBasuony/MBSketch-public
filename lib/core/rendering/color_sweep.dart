import 'dart:math' as math;
import 'dart:ui';

typedef ColorMark = ({Path mask, Offset tip, double? pressure});

abstract interface class ColorMotion {
  ColorMark at(double progress);
}

/// The rightmost point of a rounded brush follows alternating diagonal strokes.
/// At each height, the trailing offset changes more slowly than the tip's
/// horizontal advance, so reversing direction never uncovers painted pixels.
final class ColorSweep implements ColorMotion {
  ColorSweep(this.size, double seconds, {this.fromRight = false})
    : passes = (seconds * 5).round().clamp(2, 14);

  final Size size;
  final bool fromRight;
  final int passes;

  @override
  ColorMark at(double progress) {
    final step = progress.clamp(0.0, 1.0) * passes;
    final i = step.floor();
    final t = step - i;
    final travel = t - .32 * math.sin(2 * math.pi * t) / (2 * math.pi);
    final y = i.isEven ? travel : 1 - travel;
    final width = size.width / passes;
    final tip = Offset((i + travel) * width, y * size.height);

    double edge(double v) {
      final d = v - y;
      final grain = .86 + .08 * math.sin(43 * v) + .05 * math.sin(107 * v);
      final trail = grain * (math.sqrt(d * d + .01) - .1);
      // Settle the trailing pigment as the final stroke reaches the corner.
      final remaining = passes - i - travel;
      return math.max(0, tip.dx - width * trail * math.min(1, remaining));
    }

    double x(double distance) => fromRight ? size.width - distance : distance;
    final point = Offset(x(tip.dx), tip.dy);
    final mask = Path()..moveTo(x(0), 0);
    const samples = 128;
    for (var j = 0; j <= samples; j++) {
      final v = j / samples;
      if (v >= y && v - 1 / samples < y) mask.lineTo(point.dx, point.dy);
      mask.lineTo(x(edge(v)), v * size.height);
    }
    mask
      ..lineTo(x(0), size.height)
      ..close();
    return (mask: mask, tip: point, pressure: null);
  }
}
