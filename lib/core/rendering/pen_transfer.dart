import 'dart:math' as math;
import 'dart:ui';

import 'natural_lift.dart';

const penTransferKey = 'FlutterPenTransferV1';

// Short acceleration and braking phases keep the peak speed bounded
// even when the outgoing voice interval is only a few frames long.
double _travel(double t) {
  const ramp = .18;
  if (t < ramp) return t * t / (2 * ramp * (1 - ramp));
  if (t > 1 - ramp) return 1 - _travel(1 - t);
  return (t - ramp / 2) / (1 - ramp);
}

/// Ease out of contact and brake before touching down. The arc is expressed
/// in artwork units, so zoom and export resolution cannot move the tip.
Offset liftedTip(Offset from, Offset to, double t, double limit) {
  final u = _travel(t);
  final height = math.min((to - from).distance * .13, limit);
  return Offset.lerp(from, to, u)! - Offset(0, height * 4 * u * (1 - u));
}

typedef PenContact = ({Offset point, double scale});

/// Reserve the end of a contiguous voiced interval for travel. No samples
/// outside that interval are retimed, including pauses and the next cue.
final class PenTransfer {
  PenTransfer._(
    this.from,
    this.to,
    this.start,
    this.lift,
    this.end,
    this.height,
    this.natural,
  );

  final PenContact from, to;
  final bool natural;
  final double start, lift, end, height;

  static PenTransfer? plan(
    PenContact from,
    PenContact to,
    double availableFrom,
    double end,
    double boardWidth,
    double fps, {
    bool natural = false,
  }) {
    final distance = (to.point - from.point).distance / boardWidth;
    final available = end - availableFrom;
    if (!distance.isFinite || distance < .018 || available < 3 / fps - 1e-8) {
      return null;
    }
    final desired = .047 + .245 * math.sqrt(distance);
    final cap = math.min(
      available * (distance > .5 ? .52 : .38),
      available - 2 / fps,
    );
    final duration = math.min(desired, cap);
    if (duration < 1 / fps) return null;
    final lift = end - duration;
    return PenTransfer._(
      from,
      to,
      availableFrom,
      lift,
      end,
      boardWidth * .057,
      natural,
    );
  }

  double paintTime(double time) {
    if (time <= start || time >= end) return time;
    if (time >= lift) return end;
    return start + (end - start) * (time - start) / (lift - start);
  }

  PenContact? at(double time) {
    if (time < lift || time >= end) return null;
    final t = (time - lift) / (end - lift);
    if (natural) {
      final progress = transferProgress(t);
      final clearance = liftEnvelope(progress, end - lift);
      return (
        point: airborneTip(from.point, to.point, progress, clearance, height),
        scale:
            (from.scale + (to.scale - from.scale) * progress) *
            (1 + .035 * clearance),
      );
    }
    final u = _travel(t);
    return (
      point: liftedTip(from.point, to.point, t, height),
      scale:
          (from.scale + (to.scale - from.scale) * u) *
          (1 + .035 * 4 * u * (1 - u)),
    );
  }
}
