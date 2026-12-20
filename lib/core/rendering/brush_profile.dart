import 'dart:math' as math;

/// Stable from frame to frame, including seeks and exports.
final class BrushProfile {
  const BrushProfile(this.index, this.detail, this.seconds);
  final int index;
  final double detail, seconds;

  double get tilt => (index.isEven ? 1 : -1) * (.08 + .16 * (1 - detail));
  bool get reverse => index % 3 == 1;
  int get maxPasses => (seconds * 7).round().clamp(1, 7);

  /// Ease into contact, load pigment through the middle, taper on lift.
  double pressure(double t, int row) {
    final contact = math.sin(math.pi * t);
    final variation = math.sin((index + row) * 2.4 + math.pi * 2 * t);
    return .36 + contact * (.56 - .14 * detail + .07 * variation);
  }
}
