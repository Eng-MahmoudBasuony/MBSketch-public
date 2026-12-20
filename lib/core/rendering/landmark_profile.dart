import 'dart:math' as math;
import 'dart:ui';

import '../document/domain/grip_landmarks.dart';
import 'hand_profile.dart';

/// Limit the reach of each joint to its observed finger segment.
final class LandmarkProfile extends HandProfile {
  LandmarkProfile(this.grip)
    : super(
        size: grip.size,
        cap: grip.cap,
        clearance: grip.radius + grip.size.longestSide * .009,
        index: _finger(grip.index),
        distal: grip.indexDip == null
            ? null
            : _finger((base: grip.index.pad, pad: grip.indexDip!)),
        thumb: _finger(grip.thumb),
        middle: _finger(grip.middle),
        wrist: grip.wrist,
        arm: (grip.wrist - grip.palm) / (grip.wrist - grip.palm).distance,
        gain: grip.vision ? .74 : .5,
      );
  final GripLandmarks grip;
  static FingerRegion _finger(FingerAxis finger) {
    final distance = (finger.pad - finger.base).distance;
    return FingerRegion(
      finger.base,
      finger.pad,
      Offset(distance * 1.05, distance * 1.05),
    );
  }

  @override
  bool get mirrored => grip.mirrored;
  @override
  int get columns =>
      (size.width / size.longestSide * 112).ceil().clamp(24, 112);
  @override
  int get rows => (size.height / size.longestSide * 112).ceil().clamp(24, 112);
  @override
  double mobility(Offset p, Offset tip) {
    final axis = cap - tip, d = p - tip;
    final t = ((d.dx * axis.dx + d.dy * axis.dy) / axis.distanceSquared).clamp(
      0.0,
      1.0,
    );
    final distance = (d - axis * t).distance;
    return smoothWeight((distance - clearance) / _ramp);
  }

  late final _palmLength = (wrist - grip.palm).distance;
  late final _ramp = _shaftFalloff();

  double _shaftFalloff() {
    if (grip.indexDip == null) {
      return math.max(size.longestSide * .065, grip.radius * 1.6);
    }
    // Longer fingers have more leverage. Spread the deformation over
    // enough vertices to keep triangles ordered during opposing turns.
    final reach = [
      index,
      middle,
      thumb,
    ].map((f) => (f.pad - f.pivot).distance).reduce(math.max);
    return math.max(
      reach * .44,
      math.max(size.longestSide * .055, grip.radius * 1.4),
    );
  }

  @override
  double wristWeight(Offset point) {
    final d = point - wrist;
    if (grip.indexDip != null) {
      final along = (d.dx * arm.dx + d.dy * arm.dy) / _palmLength;
      return smoothWeight(.52 + along * 1.35);
    }
    return smoothWeight(
      .5 + (d.dx * arm.dx + d.dy * arm.dy) / size.longestSide * 5,
    );
  }
}
