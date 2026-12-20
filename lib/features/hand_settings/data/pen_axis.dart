import 'dart:math' as math;
import 'dart:ui';

import 'hand_silhouette.dart';

typedef PenAxis = ({Offset tip, Offset cap, double radius});

/// Find a tapered extremity with a continuous narrow shaft behind it.
/// All distances scale with the visible silhouette, including padded PNGs.
final class PenDetector {
  PenDetector(this.image);
  final HandSilhouette image;
  late final unit = image.bounds.longestSide / 100;
  static final _directions = List.generate(
    64,
    (i) => Offset.fromDirection(i * math.pi / 32),
  );

  PenAxis? detect() {
    var best = double.infinity;
    Offset? tip, axis;
    for (final p in image.edges) {
      final inner = _ring(p, 2.5);
      if (inner.count < 2 || inner.count > 19) continue;
      final outer = _ring(p, 6);
      if (outer.count < 2 ||
          outer.count > 19 ||
          outer.sum.distance < outer.count * .88) {
        continue;
      }
      final d = outer.sum / outer.sum.distance;
      if (!image.contains(p + d * unit * 4) ||
          !image.contains(p + d * unit * 8)) {
        continue;
      }
      final score =
          inner.count + outer.count * .65 - (outer.sum.distance / outer.count);
      if (score < best) {
        tip = p;
        axis = d;
        best = score;
      }
    }
    return tip == null || axis == null
        ? null
        : _trace(_extreme(tip, axis), axis);
  }

  // The narrowest cross-section may sit a few pixels behind a rounded nib.
  Offset _extreme(Offset tip, Offset axis) {
    var result = tip, best = 0.0;
    final normal = Offset(-axis.dy, axis.dx);
    for (final point in image.edges) {
      final delta = tip - point;
      if (delta.distance > unit * 1.7) continue;
      final forward = delta.dx * axis.dx + delta.dy * axis.dy;
      final lateral = delta.dx * normal.dx + delta.dy * normal.dy;
      final score = forward - .16 * lateral.abs();
      if (score > best) {
        result = point;
        best = score;
      }
    }
    // Average the contact edge to avoid snapping to one antialiased corner.
    var sum = Offset.zero, count = 0;
    for (final point in image.edges) {
      final delta = point - result;
      if (delta.distance > unit * .6) continue;
      if (delta.dx * axis.dx + delta.dy * axis.dy > unit * .14) continue;
      sum += point;
      count++;
    }
    return count == 0 ? result : sum / count.toDouble();
  }

  ({int count, Offset sum}) _ring(Offset p, double radius) {
    var sum = Offset.zero, count = 0;
    for (final d in _directions) {
      if (image.contains(p + d * (radius * unit))) {
        sum += d;
        count++;
      }
    }
    return (sum: sum, count: count);
  }

  PenAxis? _trace(Offset tip, Offset initial) {
    var best = 0.0;
    PenAxis? result;
    for (int i = -28; i <= 28; i++) {
      final d = Offset.fromDirection(initial.direction + i * math.pi / 360);
      final normal = Offset(-d.dy, d.dx);
      double end = 0, exposed = 0, width = 0, contrast = 0, confirmed = 0;
      for (int k = 2; k < 285; k++) {
        final t = k * .5;
        final p = tip + d * (unit * t);
        if (!image.contains(p)) break;
        end = t;
        final center = image.luminance(p);
        final left = image.luminance(p + normal * (unit * 5));
        final right = image.luminance(p - normal * (unit * 5));
        if (left < 0 && right < 0) {
          exposed += .5;
          confirmed = t;
          if (t >= 5) {
            for (double w = .5; w <= 5; w += .5) {
              if (!image.contains(p + normal * (unit * w)) ||
                  !image.contains(p - normal * (unit * w))) {
                break;
              }
              width = math.max(width, w);
            }
          }
        } else if (center < 110 &&
            (left < 0 || left > center + 40) &&
            (right < 0 || right > center + 40)) {
          contrast += .5;
          confirmed = t;
        }
      }
      if (confirmed > 15 && end - confirmed > 6) end = confirmed;
      if (end < 18 || exposed < 4 || width < .5) continue;
      final score =
          exposed +
          contrast +
          width * 2 +
          math.min(end, 70) * .12 -
          i.abs() * .14;
      if (score > best) {
        result = (
          tip: tip,
          cap: tip + d * (end * unit),
          radius: (width + 2) * unit,
        );
        best = score;
      }
    }
    return result;
  }
}
