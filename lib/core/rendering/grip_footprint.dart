import 'dart:math' as math;
import 'dart:ui';

import '../document/domain/grip_landmarks.dart';
import '../document/domain/drawing_hands.dart';
import '../document/domain/project.dart';
import 'artwork.dart';
import 'hand_rig.dart';

/// Logical board offsets from the nib, before animation and camera scale.
typedef GripShape = ({Offset palm, Offset wrist, Offset arm, double radius});

GripShape? gripShape(ArtworkStore store, ProjectSettings settings) {
  final id = settings.hand;
  final custom = settings.customHandPlacement;
  final size = id == 5
      ? store.customHandSizes[settings.customHand]
      : store.handSizes[id];
  if (size == null) return null;
  if (id == 5) {
    final marks = custom.landmarks;
    if (marks == null) return null;
    final tip = Offset(
      custom.tipX * marks.size.width,
      custom.tipY * marks.size.height,
    );
    final ratio = size.height * custom.scale / marks.size.height;
    final axis = marks.wrist - marks.palm;
    if (axis.distance < 1) return null;
    return (
      palm: (marks.palm - tip) * ratio,
      wrist: (marks.wrist - tip) * ratio,
      arm: axis / axis.distance,
      radius: size.height * custom.scale * .19,
    );
  }
  final entry = HandRig.template(id);
  if (entry == null) return null;
  final profile = entry.profile;
  final factor = size.height / profile.size.height;
  Offset orient(Offset p) => id >= 6 ? additionalHands[id - 6].rotate(p) : p;
  Offset local(Offset p) => orient(p - entry.tip) * factor;
  final palm =
      (profile.index.pivot + profile.middle.pivot + profile.thumb.pivot) / 3;
  return (
    palm: local(palm),
    wrist: local(profile.wrist),
    arm: orient(profile.arm),
    radius: size.height * .19,
  );
}

/// Probe the knuckles, wrist and forearm rather than the entire transparent PNG.
/// A zero conflict leaves the hand fully opaque.
double gripConflict(
  GripShape shape,
  Offset tip,
  double angle,
  double scale,
  List<Rect> obstacles,
) {
  if (obstacles.isEmpty) return 0;
  final c = math.cos(angle) * scale, s = math.sin(angle) * scale;
  double overlap(Offset local, double width) {
    final p =
        tip + Offset(c * local.dx - s * local.dy, s * local.dx + c * local.dy);
    final radius = shape.radius * scale * width;
    var nearest = radius * radius;
    for (final r in obstacles) {
      if (p.dy < r.top - radius || p.dy > r.bottom + radius) continue;
      final dx = p.dx - p.dx.clamp(r.left, r.right);
      final dy = p.dy - p.dy.clamp(r.top, r.bottom);
      if (dx == 0 && dy == 0) return 1;
      nearest = math.min(nearest, dx * dx + dy * dy);
    }
    return 1 - math.sqrt(nearest) / radius;
  }

  return .23 * overlap(shape.palm * .52, .58) +
      .32 * overlap(shape.palm, 1) +
      .21 * overlap(Offset.lerp(shape.palm, shape.wrist, .55)!, 1.04) +
      .14 * overlap(shape.wrist, .73) +
      .06 * overlap(shape.wrist + shape.arm * shape.radius * 1.25, .58) +
      .04 * overlap(shape.wrist + shape.arm * shape.radius * 2.12, .5);
}
