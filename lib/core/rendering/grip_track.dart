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
import 'text/text_direction.dart';
import 'writing_clearance.dart';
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
    this._layers,
  );
  final List<GraphicPlan> _layers;
  late final bool supportsFraming =
      _layers.isNotEmpty &&
      _layers.every(
        (layer) =>
            layer.motion != null &&
            layer.duration > 0 &&
            !layer.graphic.preDrawn &&
            layer.graphic.route == null &&
            !layer.artwork.isRaster &&
            layer.exit == null,
      );

  double writingWeight(double t) => _layers.writingWeight(t);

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
    final directions = <GraphicPlan, TextDirection>{};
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
      final row =
          sampler?.costsAt(i, active) ??
          _probeCosts(scene, size, shape, active, time, pixelAware);
      if (active.graphic.text != null) {
        final direction = directions.putIfAbsent(
          active,
          () => graphicParagraphDirection(active.graphic),
        );
        final angles = forecast == null ? _angles : _fineAngles;
        final wrist = scene.graphics.handAt(time).wrist.angle;
        for (final (k, angle) in angles.indexed) {
          row[k] += writingClearanceCost(
            shape.palm,
            angle + wrist,
            active.graphic.rotation,
            direction,
          );
        }
      }
      costs.add(row);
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
      scene.graphics,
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
