import 'dart:ui';

import '../document/domain/hand_fit.dart';
import 'hand_profile.dart';

/// Register joint centres on the upload. Keep resolution bounded even for
/// high-DPI photos, and measure falloff in reference pixels.
final class ImportedHandProfile extends HandProfile {
  ImportedHandProfile._(
    this.sx,
    this.sy,
    HandFit fit,
    HandProfile ref,
    Offset Function(Offset) point,
    FingerRegion Function(FingerRegion) region,
  ) : super(
        size: fit.size,
        cap: fit.cap,
        clearance: ref.clearance,
        index: region(ref.index),
        thumb: region(ref.thumb),
        middle: region(ref.middle),
        distal: ref.distal == null ? null : region(ref.distal!),
        wrist: point(ref.wrist),
        arm: ref.arm,
        gain: ref.gain * .8,
      );

  final double sx, sy;
  factory ImportedHandProfile(HandFit fit, HandProfile ref) {
    final sx = fit.extent.dx / ref.size.width,
        sy = fit.extent.dy / ref.size.height;
    Offset point(Offset p) => fit.origin + Offset(p.dx * sx, p.dy * sy);
    FingerRegion region(FingerRegion v) => FingerRegion(
      point(v.pivot),
      point(v.pad),
      Offset(v.radius.dx * sx.abs(), v.radius.dy * sy),
    );
    return ImportedHandProfile._(sx, sy, fit, ref, point, region);
  }
  @override
  bool get mirrored => sx < 0;
  @override
  int get columns => (size.width / sx.abs() / 15).ceil().clamp(32, 128);
  @override
  int get rows => (size.height / sy / 15).ceil().clamp(32, 128);
  Offset _local(Offset delta) => Offset(delta.dx / sx, delta.dy / sy);
  @override
  double mobility(Offset p, Offset tip) {
    final axis = _local(cap - tip), delta = _local(p - tip);
    final t = ((axis.dx * delta.dx + axis.dy * delta.dy) / axis.distanceSquared)
        .clamp(0.0, 1.0);
    return smoothWeight(((delta - axis * t).distance - clearance) / 80);
  }

  @override
  double wristWeight(Offset point) {
    final d = _local(point - wrist);
    return smoothWeight((d.dx * arm.dx + d.dy * arm.dy + 130) / 245);
  }
}
