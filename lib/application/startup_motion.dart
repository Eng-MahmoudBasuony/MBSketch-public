import 'dart:math' as math;

/// Loading motion is decorative, never a percentage of completed preparation.
/// Advance only by bounded displayed-frame intervals, avoiding a jump after a stall.
class StartupMotion {
  static const maximumFrameSeconds = 1 / 30;
  static const soundFreshness = Duration(milliseconds: 120);
  static const waitingEnd = .96;
  double progress = 0;
  double velocity = 0;

  void advance(double seconds, {required bool ready}) {
    if (!seconds.isFinite || seconds <= 0 || progress == 1) return;
    final dt = math.min(seconds, maximumFrameSeconds);
    final target = ready
        ? math.max(.18, (1 - progress) / .35)
        : math.max(0, (waitingEnd - progress) / 1.4);
    velocity += (target - velocity) * (1 - math.exp(-dt / .12));
    progress = math.min(ready ? 1 : waitingEnd, progress + velocity * dt);
    if (ready && progress > .999) progress = 1;
  }
}
