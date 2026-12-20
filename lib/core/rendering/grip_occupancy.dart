import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'hand_silhouette.dart';
import 'wrist_motion.dart';

/// A reusable scene-space index. Each occupied cell represents part of an
/// actual ink run. The camera is tested separately at each pose.
class GripOccupancy {
  GripOccupancy(Size size) : unit = size.longestSide / 320;
  final double unit;
  final _cells = Uint8List(320 * 320);
  bool _empty = true;

  void rebuild(Iterable<Rect> ink) {
    _cells.fillRange(0, _cells.length, 0);
    _empty = true;
    for (final r in ink) {
      final left = (r.left / unit).floor().clamp(0, 320);
      final right = (r.right / unit).ceil().clamp(0, 320);
      if (right <= left) continue;
      final end = (r.bottom / unit).ceil().clamp(0, 320);
      for (int y = (r.top / unit).floor().clamp(0, 320); y < end; y++) {
        _cells.fillRange(y * 320 + left, y * 320 + right, 1);
        _empty = false;
      }
    }
  }

  double cost(
    HandSilhouette hand,
    Offset tip,
    double scale,
    double angle,
    WristPose wrist,
    Rect view,
  ) {
    if (_empty || hand.samples.isEmpty) return 0;
    final c = math.cos(angle + wrist.angle) * scale;
    final s = math.sin(angle + wrist.angle) * scale;
    var hits = 0;
    for (final point in hand.samples) {
      final x = point.dx * (1 + wrist.tilt), y = point.dy * (1 - wrist.tilt);
      final px = tip.dx + c * x - s * y, py = tip.dy + s * x + c * y;
      if (px < view.left ||
          px >= view.right ||
          py < view.top ||
          py >= view.bottom) {
        continue;
      }
      final i = (px / unit).floor(), j = (py / unit).floor();
      if (i >= 0 && i < 320 && j >= 0 && j < 320) hits += _cells[j * 320 + i];
    }
    return hits / hand.samples.length;
  }
}
