import 'dart:math' as math;
import 'dart:ui';

/// Anchor, moving pad and falloff radii, all in the unrotated PNG.
final class FingerRegion {
  const FingerRegion(this.pivot, this.pad, this.radius);
  final Offset pivot, pad, radius;

  double weight(Offset point) {
    final delta = point - pad;
    final x = delta.dx / radius.dx, y = delta.dy / radius.dy;
    return smoothWeight(1 - x * x - y * y);
  }
}

double smoothWeight(double value) {
  final t = value.clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

base class HandProfile {
  const HandProfile({
    this.size = const Size(1536, 1024),
    required this.cap,
    required this.clearance,
    required this.index,
    required this.thumb,
    required this.middle,
    required this.wrist,
    this.arm = const Offset(0, 1),
    this.distal,
    this.gain = .78,
    this.writingTip = Offset.zero,
  });
  final Size size;
  final FingerRegion index, thumb, middle;
  final FingerRegion? distal;
  final Offset wrist, arm, cap;

  /// Offset to the opaque pencil point after the fine writing grip is applied.
  final Offset writingTip;
  final double clearance, gain;

  bool get mirrored => false;
  int get columns => (size.width / 16).ceil();
  int get rows => (size.height / 16).ceil();

  double mobility(Offset p, Offset tip) {
    final axis = cap - tip, delta = p - tip;
    final t = ((delta.dx * axis.dx + delta.dy * axis.dy) / axis.distanceSquared)
        .clamp(0.0, 1.0);
    final distance = (delta - axis * t).distance;
    return smoothWeight((distance - clearance) / 80);
  }

  double wristWeight(Offset point) {
    final d = point - wrist;
    final length = d.dx * arm.dx + d.dy * arm.dy;
    return smoothWeight((length + 130) / 245);
  }
}

/// Preserve the original fineliner's mesh and calibrated shaft mask.
final class FinelinerProfile extends HandProfile {
  const FinelinerProfile({
    required super.index,
    required super.thumb,
    required super.middle,
    required super.distal,
    required super.wrist,
  }) : super(
         size: const Size(1106, 1422),
         cap: const Offset(431, 661),
         clearance: 66,
         gain: 1,
       );

  @override
  int get columns => 56;
  @override
  int get rows => 72;

  @override
  double mobility(Offset p, Offset tip) {
    final shaft = ((p.dx - tip.dx) * .84 - (p.dy - tip.dy) * .54).abs();
    return math.max(
      smoothWeight((shaft - clearance) / 88),
      smoothWeight((p.dy - 729) / 150),
    );
  }

  @override
  double wristWeight(Offset point) => smoothWeight((point.dy - 525) / 310);
}
