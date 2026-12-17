part of 'startup_illustration.dart';

/// Tracks motion between presented frames. A resumed frame must not sound
/// like the unpresented intervening motion.
class _PresentedSpeed {
  Duration? _lastTime;
  double _lastProgress = 0;
  double sample(Duration time, double progress) {
    final previous = _lastTime;
    final distance = progress - _lastProgress;
    _lastTime = time;
    _lastProgress = progress;
    if (previous == null) return 0;
    final delta = time - previous;
    if (delta > StartupMotion.soundFreshness || delta <= Duration.zero) {
      return 0;
    }
    final seconds = delta.inMicroseconds / Duration.microsecondsPerSecond;
    return (distance / seconds).clamp(0.0, 1.0);
  }
}
