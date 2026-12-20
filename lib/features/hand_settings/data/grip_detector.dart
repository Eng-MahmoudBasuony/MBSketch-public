import 'dart:math' as math;
import 'dart:ui';

import '../../../core/document/domain/grip_landmarks.dart';
import 'hand_silhouette.dart';
import 'pen_axis.dart';

/// On platforms without a pose model, measure cross sections on either
/// side of the shaft. Reject grips without a distinct palm and forearm.
final class GripDetector {
  GripDetector(this.image, this.pen);
  final HandSilhouette image;
  final PenAxis pen;
  late final step = image.bounds.longestSide / 100;
  late final axis = (pen.cap - pen.tip) / (pen.cap - pen.tip).distance;
  late final normal = Offset(-axis.dy, axis.dx);

  Offset? _pad(double side) {
    for (var i = 5; i < 40; i++) {
      final center = pen.tip + axis * (step * i);
      final offset = normal * side;
      var width = pen.radius;
      while (width < step * 22 && image.contains(center + offset * width)) {
        width += step;
      }
      if (width > pen.radius + step * 5) {
        return center + offset * ((width + pen.radius) / 2);
      }
    }
    return null;
  }

  Offset? _palm() {
    final b = image.bounds;
    Offset? result;
    var best = step * 7;
    final rays = List.generate(
      16,
      (i) => Offset.fromDirection(i * math.pi / 8),
    );
    for (var y = b.top; y < b.bottom; y += step * 2) {
      for (var x = b.left; x < b.right; x += step * 2) {
        final p = Offset(x, y);
        if (!image.contains(p) || (p - pen.tip).distance > step * 63) continue;
        var radius = step;
        while (radius < step * 32 &&
            rays.every((ray) => image.contains(p + ray * radius))) {
          radius += step;
        }
        if (radius > best) {
          result = p;
          best = radius;
        }
      }
    }
    return result;
  }

  GripLandmarks? estimate() {
    final palm = _palm(), a = _pad(-1), b = _pad(1);
    if (palm == null || a == null || b == null) return null;
    final direction = (palm - pen.tip);
    final arm = image.edges
        .where(
          (p) =>
              (p - palm).distance > step * 30 &&
              (p - palm).dx * direction.dx + (p - palm).dy * direction.dy > 0,
        )
        .toList();
    if (arm.isEmpty) return null;
    final end = arm.reduce((a, b) => a + b) / arm.length.toDouble();
    final wrist = Offset.lerp(palm, end, .58)!;
    if (!image.contains(wrist)) return null;
    final upper = (a - wrist).distance > (b - wrist).distance ? a : b;
    final lower = upper == a ? b : a;
    final middle = Offset.lerp(lower, wrist, .28)!;
    return validatedGrip((
      size: image.size,
      cap: pen.cap,
      radius: pen.radius,
      wrist: wrist,
      index: (pad: upper, base: Offset.lerp(upper, palm, .55)!),
      thumb: (pad: lower, base: Offset.lerp(lower, palm, .6)!),
      middle: (pad: middle, base: palm),
      indexDip: null,
      vision: false,
    ));
  }
}
