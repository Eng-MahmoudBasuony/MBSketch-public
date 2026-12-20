import 'dart:math' as math;
import 'dart:ui';

/// Integrate a trapezoidal acceleration profile. Acceleration is zero at
/// both contacts and joins the constant-speed section continuously.
double transferProgress(double t) {
  const ramp = .28, edge = .045;
  const cruise = 1 / (1 - ramp);
  const acceleration = cruise / (ramp - edge);
  if (t <= 0) return 0;
  if (t >= 1) return 1;
  if (t > .5) return 1 - transferProgress(1 - t);
  final line = cruise * (t - ramp / 2);
  if (t >= ramp) return line;
  double start(double x) => acceleration * x * x * x / (6 * edge);
  if (t < edge) return start(t);
  if (t > ramp - edge) return line + start(ramp - t);
  return acceleration * (t * (t - edge) + edge * edge / 3) / 2;
}

/// A short flight has less time to clear the surface. Reach full clearance
/// just before mid-flight and settle the grip before contact.
double liftEnvelope(double phase, double seconds) {
  return liftArch(phase) * (seconds / .16).clamp(.35, 1.0);
}

double liftArch(double phase) =>
    4 * phase * (1 - phase) * (1 + .16 * (1 - 2 * phase));

Offset airborneTip(
  Offset from,
  Offset to,
  double progress,
  double clearance,
  double limit,
) {
  final height = math.min((to - from).distance * .13, limit);
  return Offset.lerp(from, to, progress)! - Offset(0, height * clearance);
}
