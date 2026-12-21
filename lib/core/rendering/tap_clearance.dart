import 'dart:typed_data';

import 'hand_rig.dart';

/// Hold the pencil farther up the shaft for fine lettering. Only the
/// exposed point changes length. Fingers and wrist move together without
/// changing their relative positions or overwriting the original texture.
final class WritingGrip {
  WritingGrip._(HandRig rig) {
    final shaft = rig.profile.cap - rig.tip;
    final length = shaft.distance;
    if (length == 0 || rig.profile.clearance <= 0) return;
    final unit = shaft / length;
    final edge = rig.profile.clearance;
    final reach = length * .065;
    final source = rig.coordinates;
    _rest = Float32List.fromList(source);
    for (var i = 0; i < source.length; i += 2) {
      final x = source[i] - rig.tip.dx, y = source[i + 1] - rig.tip.dy;
      final along = x * unit.dx + y * unit.dy;
      final t = (along / edge).clamp(0.0, 1.0);
      final shift = reach * t;
      final taper = 1.4 * t * (1 - t);
      _rest![i] += shift * unit.dx - (x - along * unit.dx) * taper;
      _rest![i + 1] += shift * unit.dy - (y - along * unit.dy) * taper;
    }
  }

  Float32List? _rest;
  static final _cache = Expando<WritingGrip>();

  static Float32List positions(
    HandRig rig,
    Float32List base, [
    double weight = 1,
  ]) {
    final rest = (_cache[rig] ??= WritingGrip._(rig))._rest;
    if (rest == null) return base;
    if (identical(base, rig.coordinates)) {
      if (weight == 1) return rest;
      base = Float32List.fromList(base);
    }
    // Joint animation already owns a per-frame buffer.
    for (var i = 0; i < base.length; i++) {
      base[i] += weight * (rest[i] - rig.coordinates[i]);
    }
    return base;
  }
}
