import 'dart:math' as math;
import 'dart:ui';

import '../document/domain/board_action.dart';
import 'grip_footprint.dart';
import 'grip_occupancy.dart';
import 'hand_silhouette.dart';
import 'grip_obstacles.dart';
export 'grip_obstacles.dart' show visibleObstacles, pixelGripKey;
import 'scene_wrist.dart';
import 'timeline.dart';
import 'stroke_forecast.dart';

part 'grip_prediction.dart';
part 'grip_solver.dart';

const gripTrackKey = 'MBSketchGripTrackV1';
const gripScale = .68;
const conflictThreshold = .005;
const _angles = [-.60, -.32, -.04, .24, .52, .80, 1.08];

// Midpoints let the wrist anticipate a turn without committing to a full
// slot. Halving the sample period preserves the angular speed limit.
final _fineAngles = List<double>.unmodifiable([
  for (final (i, a) in _angles.indexed) ...[
    a,
    if (i + 1 < _angles.length) (a + _angles[i + 1]) / 2,
  ],
]);

Rect gripViewport(ScenePlan scene, Size size, double time) {
  final camera = scene.cameraTimeline.resolve(size, time);
  return (-camera.translate / camera.scale) & (size / camera.scale);
}

final class GripTrack {
  GripTrack._(
    this.shape,
    this.size,
    this._step,
    this._anglesByTime,
    this.pixelAware,
    this.usesSilhouette,
    this.predictive,
  );
  final bool pixelAware, usesSilhouette, predictive;
  final GripShape shape;
  final Size size;
  final double _step;
  final List<double> _anglesByTime;
  static final _tracks = Expando<GripTrack>();

  static GripTrack forScene(ScenePlan scene, Size size, GripShape shape) {
    final cached = _tracks[scene];
    if (cached != null && cached.shape == shape && cached.size == size) {
      return cached;
    }
    final pixelAware = scene.scene.sourceJson[pixelGripKey] == true;
    final hand = scene.silhouette?.shape == shape ? scene.silhouette : null;
    final predict =
        hand != null && scene.scene.sourceJson[predictiveGripKey] == true;
    final step = math.max(predict ? .08 : .16, scene.duration / 1200);
    final forecast = predict ? GripPrediction(shape.palm, step) : null;
    final sampler = hand == null
        ? null
        : _GripSampler(scene, hand, size, step, forecast);
    final costs = <List<double>>[];
    for (var i = 0; i <= (scene.duration / step).ceil(); i++) {
      final time = step * i;
      final active = scene.graphics
          .where(
            (g) =>
                time >= g.start &&
                time < g.start + g.duration &&
                g.graphic.route == null,
          )
          .firstOrNull;
      if (active == null) {
        costs.add(
          List.filled(
            forecast == null ? _angles.length : _fineAngles.length,
            0.0,
          ),
        );
        continue;
      }
      if (sampler != null) {
        costs.add(sampler.costsAt(i, active));
        continue;
      }
      final motion = active.motion;
      final tip = motion == null
          ? active.graphic.rect.center
          : boardTip(active, motion.at(active.progress(time)));
      final viewport = gripViewport(scene, size, time);
      final handScale = active.handScale(
        active.artwork.writing == null ? 1 : .55,
      );
      final scale = handScale * gripScale * viewport.width / size.width;
      final boxes = visibleObstacles(scene.graphics, time, viewport);
      final wrist = pixelAware ? scene.graphics.handAt(time).wrist.angle : 0.0;
      costs.add([
        for (final angle in _angles)
          gripConflict(shape, tip, angle + wrist, scale, boxes),
      ]);
    }
    final controls = solveGripTrack(costs, bias: forecast?.biases(costs));
    return _tracks[scene] = GripTrack._(
      shape,
      size,
      step,
      forecast == null ? controls : smoothTurns(controls),
      pixelAware,
      hand != null,
      forecast != null,
    );
  }

  double angleAt(double time) {
    final position = (time / _step).clamp(0.0, _anglesByTime.length - 1.0);
    if (predictive) return wristSpline(_anglesByTime, position);
    final index = position.floor();
    final t = position - index;
    final a = _anglesByTime[index],
        b = _anglesByTime[math.min(index + 1, _anglesByTime.length - 1)];
    return a + (b - a) * t * t * (3 - 2 * t);
  }
}
