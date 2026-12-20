import 'dart:math' as math;
import 'dart:ui';

import 'scene_wrist.dart';
import 'timeline.dart';
import 'trace_finish.dart';

/// Recover the board-space tip on the existing narration clock. A transfer
/// has priority over the stroke it is leaving, just as in layer playback.
Offset? plannedTip(GraphicPlan layer, List<GraphicPlan> layers, double time) {
  final flight = layers.activeTransfer(time);
  final travel = flight?.at(time);
  if (travel != null) return travel.point;
  final ink = flight?.paintTime(time) ?? time;
  if (layer.objectColor case final color?) {
    return boardTip(layer, color.at(paintProgress(layer, ink)).tip);
  }
  final owner = layer.graphic.sourceJson[traceOwnerKey];
  if (owner != null) {
    final finish = layers.where((g) => g.graphic.id == owner).firstOrNull;
    final fill = scheduledColorSample(finish, layer.graphic.id, ink);
    if (fill != null) return fill.point;
  }
  final motion = layer.motion;
  if (motion == null) return null;
  return boardTip(layer, motion.at(guideProgress(layer, layers, ink)));
}

/// The palm should trail the next line rather than lead it. Very short
/// changes (jitter or a stationary nib) carry little directional information.
double strokeHeadingCost(Offset palm, Offset delta, double angle) {
  if (delta.distanceSquared < 1 || palm.distanceSquared < 1) return 0;
  final alignment = math.cos(palm.direction + angle - delta.direction);
  return math.max(0.0, alignment) * math.min(1.0, delta.distance / 30);
}

/// Uniform cubic B-spline, bounded by the control poses. Its velocity and
/// acceleration agree at both sides of every sample, including reversals.
double wristSpline(List<double> angles, double position) {
  final i = position.floor();
  final t = position - i, u = 1 - t;
  double at(int k) => angles[k.clamp(0, angles.length - 1)];
  return (u * u * u * at(i - 1) +
          (4 - 6 * t * t + 3 * t * t * t) * at(i) +
          (4 - 6 * u * u + 3 * u * u * u) * at(i + 1) +
          t * t * t * at(i + 2)) /
      6;
}

/// Suppress single-sample reversals without adding latency. This symmetric
/// kernel is applied to the planned angles once, before playback.
List<double> smoothTurns(List<double> angles) => [
  for (int i = 0; i < angles.length; i++)
    (angles[math.max(0, i - 1)] +
            2 * angles[i] +
            angles[math.min(i + 1, angles.length - 1)]) /
        4,
];
