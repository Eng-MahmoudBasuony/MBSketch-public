import 'dart:math' as math;
import 'dart:ui';

import 'natural_lift.dart';

part 'hand_joints.dart';
part 'hand_mechanics.dart';
part 'finger_response.dart';

const naturalHandKey = 'MBSketchNaturalHandV1';
const wristMotionKey = 'FlutterWristMotionV1';

/// Rotation in radians and projected grip shortening about the pen tip.
typedef WristPose = ({double angle, double tilt});
const restingWrist = (angle: 0.0, tilt: 0.0);

/// A bounded, seekable track in spoken seconds. Pause duration never enters
/// the smoothing window. Each layer starts and ends in the same neutral pose.
final class WristMotion {
  WristMotion._(
    this._poses,
    this._seconds,
    this._articulated,
    this._liftSeconds,
    this._mechanics,
    this._natural,
  );
  final _HandMechanics? _mechanics;
  final bool _articulated, _natural;
  late final _FingerResponse _fingers = _FingerResponse.prepare(this);
  final double _liftSeconds;

  final List<WristPose> _poses;
  final double _seconds;

  factory WristMotion.sample(
    double seconds,
    Offset Function(double) tip, {
    bool articulated = false,
    double liftSeconds = 0,
  }) => WristMotion.track(
    seconds,
    (t) => (point: tip(t), pressure: null),
    articulated: articulated,
    liftSeconds: liftSeconds,
    mechanics: false,
  );

  factory WristMotion.track(
    double seconds,
    StrokeSample Function(double) sample, {
    required bool articulated,
    required bool mechanics,
    bool natural = false,
    double liftSeconds = 0,
  }) {
    final count = (seconds * (natural ? 64 : 32)).ceil().clamp(2, 512);
    final dt = seconds / count;
    final points = List.generate(count + 1, (i) => sample(i * dt));
    // Normalize each displacement separately, so a jump across letters
    // cannot outweigh the direction of several short pen strokes.
    final directions = List.generate(count, (i) {
      final delta = points[i + 1].point - points[i].point;
      return delta / math.max(.001, delta.distance);
    });
    final radius = (.15 / dt).ceil().clamp(1, natural ? 10 : 5);
    return WristMotion._(
      List.generate(count + 1, (i) {
        var direction = Offset.zero, total = 0.0;
        for (var k = i - radius; k < i + radius; k++) {
          if (k < 0 || k >= count) continue;
          final weight = radius - (k + .5 - i).abs();
          direction += directions[k] * weight;
          total += weight;
        }
        final edge = math.min(i, count - i) * dt;
        final envelope = .5 - .5 * math.cos(math.pi * math.min(1, edge / .17));
        final d = direction * (envelope / total);
        // Across the grip turns the wrist. Along it changes the projected tilt.
        return (
          angle: .15 * d.dy - .115 * d.dx,
          tilt: .035 * d.dx + .027 * d.dy,
        );
      }),
      seconds,
      articulated,
      liftSeconds,
      mechanics && articulated ? _HandMechanics.prepare(points, dt) : null,
      natural,
    );
  }

  double _fade(double spoken) {
    final edge = math.min(spoken, _seconds - spoken);
    final t = (edge / .16).clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }

  WristPose at(double spoken) {
    final direct = _direction(spoken);
    final mechanics = _mechanics;
    if (mechanics == null) return direct;
    final state = mechanics.at((spoken / _seconds).clamp(0.0, 1.0));
    return mechanics.wrist(
      direct,
      _direction(spoken - .072),
      state,
      _fade(spoken),
    );
  }

  WristPose _direction(double spoken) {
    final x = (spoken / _seconds).clamp(0.0, 1.0) * (_poses.length - 1);
    final a = _poses[x.floor()], b = _poses[x.ceil()];
    final t = x - x.floor();
    return (
      angle: a.angle + (b.angle - a.angle) * t,
      tilt: a.tilt + (b.tilt - a.tilt) * t,
    );
  }
}
