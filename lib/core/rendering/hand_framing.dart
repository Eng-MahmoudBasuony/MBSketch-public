import 'dart:math' as math;
import 'dart:ui';

import 'grip_track.dart';
import 'ink_hand_painter.dart';
import 'stroke_forecast.dart';
import 'timeline.dart';

/// A single, bounded framing pass. The camera never chases individual strokes.
final class HandFraming {
  HandFraming._(this._step, this._sizes, this._inset, this._end, this._size);
  final double _step, _inset, _end;
  final List<double> _sizes;
  final Size _size;
  static final _cache = Expando<HandFraming>();

  static HandFraming forTrack(ScenePlan scene, GripTrack track) =>
      _cache[track] ??= _plan(scene, track);

  static HandFraming _plan(ScenePlan scene, GripTrack track) {
    final size = track.size;
    final step = math.max(.05, scene.duration / 2400);
    final layers = scene.graphics;
    final end = layers.last.playbackEnd;
    final auto = scene.scene.cameras.isEmpty && scene.duration - end >= .6;
    var inset = 0.0;
    final samples = <double>[];
    var index = 0;
    for (var i = 0; i <= (end / step).ceil(); i++) {
      final t = math.min(end - 1e-9, i * step);
      while (index + 1 < layers.length && layers[index].playbackEnd <= t) {
        index++;
      }
      final layer = layers[index];
      final local = math.max(layer.start, t);
      final point = plannedTip(layer, layers, local);
      if (point == null) {
        samples.add(.5);
        continue;
      }
      final view = gripViewport(scene, size, local);
      final angle = track.angleAt(local) + layers.handAt(local).wrist.angle;
      final shape = track.shape;
      final writing = track.writingWeight(local);
      final extent = shape.wrist.distance + writing * shape.radius * .26;
      final wrist = Offset.fromDirection(
        shape.wrist.direction + angle,
        extent * gripScale,
      );
      final room = _room(view, point, wrist);
      final target = .56 - .07 * writing;
      samples.add(room.clamp(.33, target));
      if (auto && room < .43) {
        inset = math.max(inset, (.43 - room) * .52);
      }
    }
    return HandFraming._(
      step,
      _smooth(samples, step),
      inset.clamp(0.0, .11),
      end,
      size,
    );
  }

  static double _room(Rect view, Offset tip, Offset wrist) {
    double fit(double p, double low, double high, double d) {
      if (d.abs() < .001) return double.infinity;
      return (d > 0 ? high - p : p - low) / d.abs();
    }

    return math.min(
      fit(tip.dx, view.left, view.right, wrist.dx),
      fit(tip.dy, view.top, view.bottom, wrist.dy),
    );
  }

  // Anticipate edge contacts, then recover at the same bounded rate.
  static List<double> _smooth(List<double> values, double step) {
    final delta = .34 * step;
    for (var i = values.length - 2; i >= 0; i--) {
      values[i] = math.min(values[i], values[i + 1] + delta);
    }
    for (var i = 1; i < values.length; i++) {
      values[i] = math.min(values[i], values[i - 1] + delta);
    }
    return values;
  }

  double scaleAt(double time) {
    final p = (time / _step).clamp(0.0, _sizes.length - 1.0);
    final i = p.floor();
    return lerpDouble(_sizes[i], _sizes[p.ceil()], p - i)!;
  }

  InkHandPose adapt(InkHandPose pose, double time) => InkHandPose(
    pose.point,
    scaleAt(time),
    pose.wrist,
    pose.joints,
    pose.grip,
  );

  CameraState camera(CameraState original, double time) {
    if (_inset == 0) return original;
    final t = ((time - _end) / .58).clamp(0.0, 1.0);
    final margin = _inset * (1 - t * t * (3 - 2 * t));
    return CameraState(1 - margin, Offset(_size.width * margin * .35, 0));
  }
}
