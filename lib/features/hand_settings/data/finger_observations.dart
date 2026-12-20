import 'dart:ui';

/// Only interpolate a missing joint between reliable neighbours. Never
/// extrapolate a fingertip beyond the last observed segment.
final class FingerObservations {
  const FingerObservations(this.points);
  final Map<String, Object?> points;

  Offset? _read(String key) => switch (points[key]) {
    [final num x, final num y] when x.isFinite && y.isFinite => Offset(
      x.toDouble(),
      y.toDouble(),
    ),
    _ => null,
  };

  Offset? get indexDip => _read('indexDip');

  Map<String, Object?> complete() {
    final result = {...points}..remove('indexDip');
    void bridge(String key, String before, String after) {
      if (_read(key) != null) return;
      final a = _read(before), b = _read(after);
      if (a == null || b == null) return;
      final center = (a + b) / 2;
      result[key] = [center.dx, center.dy];
    }

    bridge('index', 'indexBase', 'indexDip');
    bridge('thumb', 'thumbBase', 'thumbTip');
    bridge('middleBase', 'middleMcp', 'middleDip');
    // A visible distal joint is a safer support than an invisible tip.
    if (_read('middle') == null) result['middle'] = points['middleDip'];
    return result;
  }
}
