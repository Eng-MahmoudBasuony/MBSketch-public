part of 'wrist_motion.dart';

/// Exact critically damped response to a held input. Only used when
/// preparing a track, never advanced by frame callbacks.
final class _FingerSpring {
  _FingerSpring(this.frequency);
  final double frequency;
  double value = 0, velocity = 0;

  double advance(double target, double dt) {
    final error = value - target;
    final impulse = velocity + frequency * error;
    final decay = math.exp(-frequency * dt);
    value = target + (error + impulse * dt) * decay;
    velocity = (velocity - frequency * impulse * dt) * decay;
    return value;
  }
}

final class _FingerResponse {
  _FingerResponse(this._samples, this._duration);
  final List<JointPose> _samples;
  final double _duration;

  factory _FingerResponse.prepare(WristMotion motion) {
    final count = motion._poses.length - 1;
    final dt = motion._seconds / count;
    final index = _FingerSpring(66), thumb = _FingerSpring(53);
    final middle = _FingerSpring(45), wrist = _FingerSpring(36);
    final samples = List.generate(count + 1, (i) {
      final time = i * dt;
      final target = motion._targetGrip(time);
      // Return to neutral at the layer boundary without snapping or
      // carrying a pressure impulse into the next spoken interval.
      final remaining = (count - i) * dt;
      final t = (remaining / .085).clamp(0.0, 1.0);
      final settle = t * t * (3 - 2 * t);
      return (
        index: index.advance(target.index, dt) * settle,
        thumb: thumb.advance(target.thumb, dt) * settle,
        middle: middle.advance(target.middle, dt) * settle,
        wrist: wrist.advance(target.wrist, dt) * settle,
      );
    });
    return _FingerResponse(samples, motion._seconds);
  }

  JointPose at(double spoken) {
    final x = (spoken / _duration).clamp(0.0, 1.0) * (_samples.length - 1);
    final a = _samples[x.floor()], b = _samples[x.ceil()];
    final t = x - x.floor();
    double mix(double p, double q) => p + (q - p) * t;
    return (
      index: mix(a.index, b.index),
      thumb: mix(a.thumb, b.thumb),
      middle: mix(a.middle, b.middle),
      wrist: mix(a.wrist, b.wrist),
    );
  }
}
