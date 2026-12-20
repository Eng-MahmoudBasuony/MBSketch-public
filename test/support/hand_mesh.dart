import 'dart:math' as math;

import 'package:mbsketch/core/rendering/hand_rig.dart';

/// Signed double area reaches zero when a triangle collapses.
double minimumGripArea(HandRig rig) {
  final indices = rig.triangles;
  var smallest = double.infinity;
  for (var mask = 0; mask < 16; mask++) {
    double sign(int bit) => (mask & bit) == 0 ? -1 : 1;
    final points = rig.positions((
      index: .225 * sign(1),
      thumb: .18 * sign(2),
      middle: .15 * sign(4),
      wrist: .11 * sign(8),
    ));
    for (var i = 0; i < indices.length; i += 3) {
      final a = indices[i] * 2, b = indices[i + 1] * 2, c = indices[i + 2] * 2;
      final area =
          (points[b] - points[a]) * (points[c + 1] - points[a + 1]) -
          (points[b + 1] - points[a + 1]) * (points[c] - points[a]);
      smallest = math.min(area, smallest);
    }
  }
  return smallest;
}
