part of 'wrist_motion.dart';

const strokePressureKey = 'FlutterStrokePressureV1';
const handMechanicsKey = 'FlutterHandMechanicsV1';

/// Null pressure denotes an uninstrumented outline. Zero denotes a lifted pen.
typedef StrokeSample = ({Offset point, double? pressure});
typedef _Response = ({double speed, double load});

/// Precompute muscle response in active speech time. No frame history is
/// retained during playback, so a seek produces the same pose as an export.
final class _HandMechanics {
  _HandMechanics._(this.samples);
  final List<_Response> samples;

  factory _HandMechanics.prepare(List<StrokeSample> marks, double dt) {
    var speed = 0.0, load = 0.0;
    final samples = <_Response>[];
    for (var i = 0; i < marks.length; i++) {
      final current = marks[i];
      final previous = marks[math.max(0, i - 1)];
      final velocity = (current.point - previous.point).distance / dt;
      // Saturate displacement in board units, including jumps between letters.
      final drive = velocity.isFinite ? velocity / (velocity + 320) : 0.0;
      speed += (drive - speed) * (1 - math.exp(-dt / .05));
      final pressure = current.pressure ?? (.78 - .44 * speed);
      final target = pressure.isFinite ? pressure.clamp(0.0, 1.0) : 0.0;
      final tau = target > load ? .068 : .06;
      load += (target - load) * (1 - math.exp(-dt / tau));
      samples.add((speed: speed, load: load));
    }
    return _HandMechanics._(samples);
  }

  _Response at(double progress) {
    final x = progress * (samples.length - 1);
    final a = samples[x.floor()], b = samples[x.ceil()];
    final t = x - x.floor();
    return (
      speed: a.speed + (b.speed - a.speed) * t,
      load: a.load + (b.load - a.load) * t,
    );
  }

  /// The palm follows direction changes later than the fingers. Ease back
  /// to neutral before the next layer, even for very short strokes.
  WristPose wrist(
    WristPose direct,
    WristPose trailing,
    _Response state,
    double fade,
  ) {
    final lag = .38 + .32 * state.speed;
    final turn = direct.angle + (trailing.angle - direct.angle) * lag;
    final tilt = direct.tilt + (trailing.tilt - direct.tilt) * lag;
    return (
      angle: (turn * (.84 + .25 * state.speed) * fade).clamp(-.19, .19),
      tilt: ((tilt + .016 * (state.load - .5)) * fade).clamp(-.045, .045),
    );
  }

  JointPose grip(JointPose pose, _Response state, double fade) {
    final squeeze = (state.load - .48) * fade;
    final glide = state.speed * fade;
    return (
      index: (pose.index - .16 * squeeze + .036 * glide).clamp(-.225, .225),
      thumb: (pose.thumb + .13 * squeeze - .024 * glide).clamp(-.18, .18),
      middle: (pose.middle - .085 * squeeze + .017 * glide).clamp(-.15, .15),
      wrist: (pose.wrist * (.82 + .18 * state.speed) - .022 * squeeze).clamp(
        -.11,
        .11,
      ),
    );
  }
}
