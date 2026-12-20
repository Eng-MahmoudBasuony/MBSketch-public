import 'dart:ui';

import '../../../core/document/domain/grip_landmarks.dart';
import 'hand_silhouette.dart';
import 'pen_axis.dart';

/// A finger behind the shaft can only drive the mesh on its visible side.
/// Search across the shaft for a continuous strip of finger, never across gaps.
final class IndexContact {
  IndexContact(this.image, this.pen);
  final HandSilhouette image;
  final PenAxis pen;
  late final unit = image.bounds.longestSide / 100;
  late final axis = (pen.cap - pen.tip) / (pen.cap - pen.tip).distance;
  late final normal = Offset(-axis.dy, axis.dx);

  double _dot(Offset a, Offset b) => a.dx * b.dx + a.dy * b.dy;

  FingerAxis? resolve(FingerAxis index, Offset thumb, Offset dip) {
    final side = -_dot(thumb - pen.tip, normal).sign;
    if (side == 0 || !image.contains(thumb)) return null;
    final length = (index.base - index.pad).distance;
    if ((dip - index.pad).distance > length * 1.4) return null;
    final joint = _visible(index.pad, side);
    final contact = _visible(dip, side);
    if (joint == null || contact == null) return null;
    final span = (contact - joint).distance;
    if (span < unit * 3 || span > length * 1.3) return null;
    if ((contact - index.base).distance <= (joint - index.base).distance) {
      return null;
    }
    return (base: joint, pad: contact);
  }

  Offset? _visible(Offset predicted, double side) {
    final d = predicted - pen.tip;
    final along = _dot(d, axis);
    final across = _dot(d, normal) * side;
    if (along <= 0 || along >= (pen.cap - pen.tip).distance) return null;
    if (across > pen.radius + unit * 3) {
      return image.contains(predicted) ? predicted : null;
    }
    final center = pen.tip + axis * along;
    final outward = normal * side;
    final start = pen.radius + unit * .5;
    var end = start;
    while (end < start + unit * 10) {
      final p = center + outward * end;
      if (!image.contains(p) ||
          !image.contains(p + axis * unit) ||
          !image.contains(p - axis * unit)) {
        break;
      }
      end += unit * .25;
    }
    if (end - start < unit * 2) return null;
    final target = center + outward * ((start + end) / 2);
    return (target - predicted).distance <= unit * 8 ? target : null;
  }
}
