import 'dart:math' as math;
import 'dart:ui';

import '../../../core/document/domain/grip_landmarks.dart';
import 'hand_silhouette.dart';
import 'index_contact.dart';
import 'pen_axis.dart';

/// Move uncertain joints onto nearby finger tissue, within a bounded radius.
/// Reject distant observations instead of attaching them to an unrelated edge.
final class PoseRefinement {
  PoseRefinement(this.image, this.pen);
  final HandSilhouette image;
  final PenAxis pen;
  late final unit = image.bounds.longestSide / 100;
  late final axis = (pen.cap - pen.tip) / (pen.cap - pen.tip).distance;
  late final normal = Offset(-axis.dy, axis.dx);

  GripLandmarks? resolve(GripLandmarks pose, Offset? dip) {
    if (!image.contains(pose.wrist)) return null;
    final index = _finger(pose.index, pose.thumb.pad);
    final thumb = _finger(pose.thumb);
    final middle = _finger(pose.middle);
    if (index == null || thumb == null || middle == null) return null;
    final contact = dip == null
        ? null
        : IndexContact(image, pen).resolve(pose.index, thumb.pad, dip);
    return validatedGrip((
      size: pose.size,
      cap: pose.cap,
      radius: pose.radius,
      wrist: pose.wrist,
      index: (base: index.base, pad: contact?.base ?? index.pad),
      indexDip: contact?.pad,
      thumb: thumb,
      middle: middle,
      vision: true,
    ));
  }

  FingerAxis? _finger(FingerAxis finger, [Offset? opposite]) {
    final base = _nearest(finger.base, opposite);
    final pad = _nearest(finger.pad, opposite);
    if (base == null || pad == null) return null;
    return (base: base, pad: pad);
  }

  double _side(Offset p) {
    final d = p - pen.tip;
    return d.dx * normal.dx + d.dy * normal.dy;
  }

  Offset? _nearest(Offset p, Offset? opposite) {
    final shaft = _side(p).abs() < pen.radius && image.luminance(p) < 110;
    if (!shaft && image.contains(p)) return p;
    for (var step = 1; step <= 20; step++) {
      for (var i = 0; i < 48; i++) {
        final q = p + Offset.fromDirection(i * math.pi / 24, step * unit * .25);
        if (_side(q).abs() < pen.radius) continue;
        if (shaft && opposite != null && _side(q) * _side(opposite) > 0) {
          continue;
        }
        if (_inside(q)) return q;
      }
    }
    return null;
  }

  bool _inside(Offset p) {
    if (!image.contains(p)) return false;
    for (int i = 0; i < 12; i++) {
      final d = Offset.fromDirection(i * math.pi / 6, unit * 1.5);
      if (!image.contains(p + d)) return false;
    }
    return true;
  }
}
