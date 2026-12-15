import 'dart:math' as math;
import 'dart:ui';

import '../document/domain/project.dart';

class CameraState {
  const CameraState(this.scale, this.translate);
  final double scale;
  final Offset translate;
}

double cameraEasing(double fraction, CameraEase ease) {
  final t = fraction.clamp(0.0, 1.0);
  return switch (ease) {
    CameraEase.linear => t,
    CameraEase.easeIn => t * t,
    CameraEase.easeOut => 1 - (1 - t) * (1 - t),
    CameraEase.easeInOut =>
      t < .5 ? 2 * t * t : 1 - math.pow(-2 * t + 2, 2) / 2,
  };
}

CameraState resolveCamera(Scene scene, Size size, double t) =>
    CameraTimeline(scene.cameras).resolve(size, t);

/// WPF OrderBy is stable: the last source entry at equal start time wins.
/// Compile once per scene, then locate the last started move in logarithmic time.
class CameraTimeline {
  CameraTimeline(List<CameraMove> moves) : _moves = _ordered(moves);
  final List<CameraMove> _moves;
  static List<CameraMove> _ordered(List<CameraMove> moves) {
    final indexed = moves.where((c) => c.enabled).indexed.toList()
      ..sort((a, b) {
        final order = a.$2.start.compareTo(b.$2.start);
        return order != 0 ? order : a.$1.compareTo(b.$1);
      });
    return List.unmodifiable(indexed.map((entry) => entry.$2));
  }

  CameraState resolve(Size size, double t) {
    var low = 0, high = _moves.length;
    while (low < high) {
      final middle = low + ((high - low) ~/ 2);
      if (_moves[middle].start <= t) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    final active = low == 0 ? null : _moves[low - 1];
    if (active == null) return const CameraState(1, Offset.zero);
    final p = cameraEasing(
      (t - active.start) / math.max(.01, active.end - active.start),
      active.ease,
    );
    final s = active.fromZoom + (active.toZoom - active.fromZoom) * p;
    final from = Offset(
      size.width / 2 - active.fromX * active.fromZoom,
      size.height / 2 - active.fromY * active.fromZoom,
    );
    final to = Offset(
      size.width / 2 - active.toX * active.toZoom,
      size.height / 2 - active.toY * active.toZoom,
    );
    return CameraState(s, Offset.lerp(from, to, p)!);
  }
}
