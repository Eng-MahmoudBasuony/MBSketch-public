import 'dart:ui';

import 'artwork_placement.dart';
import 'contour_ink.dart';
import 'timeline.dart';
import 'trace_finish.dart';
import 'voice_clock.dart';
import 'wrist_motion.dart';

extension on VoiceClock {
  double elapsedAt(double spoken) {
    for (final span in spans) {
      final length = span.end - span.start;
      if (spoken <= length) return span.start + spoken;
      spoken -= length;
    }
    return spans.last.end;
  }
}

Offset boardTip(GraphicPlan layer, Offset tip) {
  final fit = placedArtwork(layer.graphic, layer.artwork.size);
  return placedTip(layer.graphic, tip, fit.offset, fit.scale);
}

/// Follow the same clock and handoffs as the ink renderer without drawing
/// frames or retaining any canvas state from the last seek.
void prepareWrists(
  List<GraphicPlan> layers,
  Map<String, GraphicPlan> finishes, {
  bool natural = false,
}) {
  bool articulated(GraphicPlan g) =>
      g.graphic.sourceJson[handJointsKey] == true;
  bool responsive(GraphicPlan g) =>
      g.graphic.sourceJson[handMechanicsKey] == true;
  bool shaped(GraphicPlan g) => g.graphic.sourceJson[strokePressureKey] == true;
  final writingPressure = finishes.values.any(shaped);
  final writingMechanics = finishes.values.any(responsive);
  final writingJoints = finishes.values.any(articulated);
  bool enabled(GraphicPlan g) => g.graphic.sourceJson[wristMotionKey] == true;
  final writingWrist = finishes.values.any(enabled);
  if (!writingWrist && !layers.any(shaped)) return;
  for (var i = 0; i < layers.length; i++) {
    final layer = layers[i];
    final clock = layer.voiceClock;
    if (clock == null || layer.exit != null) continue;
    final finish =
        finishes[layer.graphic.sourceJson[traceOwnerKey]] ??
        finishes[layer.graphic.id];
    final motion = layer.motion;
    final writing = layer.artwork.writing != null;
    final independent = finish == null && motion != null && shaped(layer);
    if (finish != null && !enabled(finish)) continue;
    if (finish == null && !independent && !(writing && writingWrist)) continue;
    if (motion == null && layer.objectColor == null) continue;
    final withPressure = finish == null
        ? independent || writingPressure
        : shaped(finish);
    final route = finish?.objectColor;
    final schedule = route?.schedule;
    final id = layer.graphic.id;
    // WristMotion prepares samples once in increasing speech time.
    // Keep this cursor local to compilation, never to playback or seeking.
    var previousInk = 0.0;
    StrokeSample sample(double spoken) {
      final time = layer.start + clock.elapsedAt(spoken);
      final flight = layer.transfer;
      final travel = flight?.at(time);
      if (travel != null) return (point: travel.point, pressure: 0.0);
      if (time >= layer.playbackEnd && flight != null) {
        return (point: flight.to.point, pressure: 0.0);
      }
      final ink = flight?.paintTime(time) ?? time;
      if (layer.objectColor case final color?) {
        final mark = color.at(paintProgress(layer, ink));
        return (point: boardTip(layer, mark.tip), pressure: mark.pressure);
      }
      final fill = scheduledColorSample(finish, id, ink);
      if (fill != null) return fill;
      final raw = layer.progress(ink);
      final progress = schedule?.ink(id, raw) ?? raw;
      final from = previousInk;
      previousInk = progress;
      return (
        point: boardTip(layer, motion!.at(progress)),
        pressure: withPressure
            ? motion.averagePressure(
                from,
                progress,
                rotation: layer.graphic.rotation,
              )
            : null,
      );
    }

    layers[i] = layer.withMotion(
      wrist: WristMotion.track(
        clock.active,
        natural: natural,
        sample,
        mechanics: finish == null
            ? independent || writingMechanics
            : responsive(finish),
        articulated: finish == null
            ? independent || writingJoints
            : articulated(finish),
        liftSeconds: layer.transfer == null
            ? 0
            : layer.playbackEnd - layer.transfer!.lift,
      ),
    );
  }
}

/// A linked outline can hand control to its owner's fill before it ends.
StrokeSample? scheduledColorSample(GraphicPlan? finish, String id, double ink) {
  final route = finish?.objectColor;
  final schedule = route?.schedule;
  final end = schedule?.ends[id];
  if (schedule == null ||
      end == null ||
      schedule.windows[id]!.color(ink) <= 0) {
    return null;
  }
  final p = schedule.progress(ink, 0);
  final mark = route!.at(p.clamp(0.0, end * (1 - 1e-10)));
  return (point: boardTip(finish!, mark.tip), pressure: mark.pressure);
}
