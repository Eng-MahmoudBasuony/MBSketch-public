part of 'grip_track.dart';

const predictiveGripKey = 'MBSketchPredictiveGripV1';

/// Add a soft lead to the existing clearance cost. Future risk never
/// changes the current frame's collision classification in the solver.
class GripPrediction {
  GripPrediction(this.palm, this.step);
  final Offset palm;
  final double step;
  final _poses = <int, ({Offset tip, double wrist})>{};

  void record(int index, Offset tip, double wrist) {
    _poses[index] = (tip: tip, wrist: wrist);
  }

  List<List<double>> biases(List<List<double>> costs) {
    final result = List.generate(
      costs.length,
      (_) => List.filled(_fineAngles.length, 0.0),
    );
    for (final entry in _poses.entries) {
      final i = entry.key, origin = entry.value;
      for (int j = i + 1; j < costs.length && (j - i) * step <= 1; j++) {
        final next = _poses[j];
        if (next == null) break;
        final delta = next.tip - origin.tip;
        if (delta.distanceSquared < 1) continue;
        final weight = step / .16 * math.exp(-(j - i) * step / .34);
        for (final (k, a) in _fineAngles.indexed) {
          final heading = strokeHeadingCost(palm, delta, a + origin.wrist);
          result[i][k] +=
              weight * (.08 * math.min(1.0, costs[j][k]) + .025 * heading);
        }
      }
    }
    return result;
  }
}

/// Check the swept path on both sides of a decision, staying within the
/// active graphic so that its obstacle grid and hand scale remain valid.
final class _GripSampler {
  _GripSampler(this.scene, this.hand, this.size, this.step, this.forecast)
    : grid = GripOccupancy(size),
      dynamicInk = scene.graphics.any((g) => g.exit != null);
  final ScenePlan scene;
  final HandSilhouette hand;
  final Size size;
  final double step;
  final GripPrediction? forecast;
  final GripOccupancy grid;
  final bool dynamicInk;
  GraphicPlan? previous;

  List<double> costsAt(int index, GraphicPlan active) {
    final time = index * step;
    if (previous != active || dynamicInk) {
      grid.rebuild(visibleObstacles(scene.graphics, time));
      previous = active;
    }
    final handScale = active.handScale(
      active.artwork.writing == null ? 1 : .55,
    );
    final motion = active.motion;
    late final fallback = motion == null
        ? active.graphic.rect.center
        : boardTip(active, motion.at(active.progress(time)));
    final angles = forecast == null ? _angles : _fineAngles;
    final costs = List.filled(angles.length, 0.0);
    var weight = 0.0;
    void add(double t, double strength) {
      if (t < active.start || t >= active.start + active.duration) return;
      final layers = scene.graphics;
      final pose = layers.handAt(t).wrist;
      final travel = layers.activeTransfer(t)?.at(t);
      final viewport = gripViewport(scene, size, t);
      final target = forecast == null
          ? null
          : travel?.point ?? plannedTip(active, layers, t);
      if (t != time && target == null) return;
      if (t == time && target != null) {
        forecast?.record(index, target, pose.angle);
      }
      final position = target ?? travel?.point ?? fallback;
      final factor = gripScale / (size.width / viewport.width).clamp(1.0, 2.0);
      final scale = (travel?.scale ?? handScale) * factor;
      for (final (i, angle) in angles.indexed) {
        costs[i] +=
            strength * grid.cost(hand, position, scale, angle, pose, viewport);
      }
      weight += strength;
    }

    add(time, 1);
    if (forecast != null && step > .10) {
      final offset = math.min(.08, step / 2);
      add(time - offset, .5);
      add(time + offset, .5);
    }
    // A sixth of the hand covering ink costs as much as a full probe hit.
    return [for (final cost in costs) cost * 6 / weight];
  }
}

List<double> _probeCosts(
  ScenePlan scene,
  Size size,
  GripShape shape,
  GraphicPlan active,
  double time,
  bool pixelAware,
) {
  final motion = active.motion;
  final tip = motion == null
      ? active.graphic.rect.center
      : boardTip(active, motion.at(active.progress(time)));
  final viewport = gripViewport(scene, size, time);
  final handScale = active.handScale(active.artwork.writing == null ? 1 : .55);
  final scale = handScale * gripScale * viewport.width / size.width;
  final boxes = visibleObstacles(scene.graphics, time, viewport);
  final wrist = pixelAware ? scene.graphics.handAt(time).wrist.angle : 0.0;
  return [
    for (final angle in _angles)
      gripConflict(shape, tip, angle + wrist, scale, boxes),
  ];
}
