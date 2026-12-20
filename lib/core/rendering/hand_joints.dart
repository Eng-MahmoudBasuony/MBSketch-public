part of 'wrist_motion.dart';

const handJointsKey = 'FlutterHandJointsV1';

/// Local joint rotations in radians, independent of the whole-hand pose.
typedef JointPose = ({double index, double thumb, double middle, double wrist});

extension GripMotion on WristMotion {
  JointPose? jointsAt(double spoken) {
    if (!_articulated) return null;
    return _natural ? _fingers.at(spoken) : _targetGrip(spoken);
  }

  JointPose _targetGrip(double spoken) {
    final now = at(spoken);
    final trailing = at(spoken - .055);
    final reach = now.tilt / .045;
    final turn = now.angle / .19;
    final lag = trailing.angle / .19;
    final settle = ((_seconds - spoken) / .095).clamp(0.0, 1.0);
    final follow = lag * settle * settle * (3 - 2 * settle);
    // Relax the grasp during travel and close it again before landing.
    final remaining = _seconds - spoken;
    final lift = remaining >= _liftSeconds || _liftSeconds <= 0
        ? 0.0
        : _natural
        ? liftEnvelope(
            transferProgress(1 - remaining / _liftSeconds),
            _liftSeconds,
          )
        : math.pow(math.sin(math.pi * remaining / _liftSeconds), 2) *
              math.min(1.0, _liftSeconds / .18);
    // Falling brush load already opens the grip. Avoid adding the full
    // legacy release on top of it during the same transfer.
    final mechanics = _mechanics;
    final release = mechanics == null ? lift : lift * .42;
    final pose = (
      index: -.115 * reach + .055 * turn + .095 * release,
      thumb: .083 * turn + .05 * reach - .075 * release,
      middle: -.065 * follow + .042 * reach + .04 * release,
      wrist: -.065 * turn - .045 * follow,
    );
    if (mechanics == null) return pose;
    final response = mechanics.at((spoken / _seconds).clamp(0.0, 1.0));
    return mechanics.grip(pose, response, _fade(spoken));
  }
}
