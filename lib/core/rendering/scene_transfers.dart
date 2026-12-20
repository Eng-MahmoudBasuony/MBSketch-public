import 'dart:math' as math;
import 'dart:ui' show Offset;

import '../document/domain/board_action.dart';
import '../document/domain/project.dart';
import 'pen_transfer.dart';
import 'timeline.dart';
import 'scene_wrist.dart';
import 'trace_finish.dart' show traceOwnerKey;

extension on GraphicPlan {
  PenContact contact(Offset tip, double scale) =>
      (point: boardTip(this, tip), scale: handScale(scale));
}

/// Resolve endpoints in playback order, before layers are sorted for
/// compositing. A fresh scene plan also invalidates old transfer geometry.
void prepareTransfers(
  List<GraphicPlan> layers,
  ProjectSettings settings, {
  bool natural = false,
}) {
  if (settings.entrance != Entrance.handDrawn) return;
  final finishes = <String, GraphicPlan>{
    for (final layer in layers)
      if (layer.objectColor != null &&
          layer.graphic.sourceJson[penTransferKey] == true)
        layer.graphic.id: layer,
  };
  if (finishes.isEmpty) {
    prepareWrists(layers, finishes, natural: natural);
    return;
  }
  GraphicPlan? owner(GraphicPlan g) =>
      finishes[g.graphic.sourceJson[traceOwnerKey]];
  bool linked(GraphicPlan g) =>
      owner(g) != null || finishes.containsKey(g.graphic.id);

  PenContact? contact(GraphicPlan g, bool last) {
    final p = last ? 1.0 : 0.0;
    final finish = owner(g);
    final route = finish?.objectColor;
    final boundary = route?.schedule?.ends[g.graphic.id];
    if (last && finish != null && route != null && boundary != null) {
      return finish.contact(route.at(boundary - 1e-10).tip, 1);
    }
    final color = g.objectColor;
    if (color != null) {
      final offset = color.schedule?.ends.values.lastOrNull ?? 0;
      return g.contact(
        color.at(last ? 1 : offset + 1e-10).tip,
        color.schedule == null ? .55 : 1,
      );
    }
    final writing = g.artwork.writing;
    if (writing != null) return g.contact(writing.at(p), .55);
    final motion = g.pacing?.motion;
    return motion == null ? null : g.contact(motion.at(p), 1);
  }

  for (var i = 0; i + 1 < layers.length; i++) {
    final current = layers[i], next = layers[i + 1];
    final clock = current.voiceClock;
    if (current.graphic.preDrawn ||
        next.graphic.preDrawn ||
        clock == null ||
        next.voiceClock == null ||
        current.exit != null ||
        next.exit != null ||
        (next.start - current.playbackEnd).abs() > 1e-8 ||
        !(linked(current) ||
            linked(next) ||
            (current.artwork.writing != null &&
                next.artwork.writing != null))) {
      continue;
    }
    final from = contact(current, true), to = contact(next, false);
    if (from == null || to == null) continue;
    final tail = clock.active * (1 - (clock.knots.lastOrNull?.time ?? 0));
    final contiguous = current.duration - clock.spans.last.start;
    final schedule = owner(current)?.objectColor?.schedule;
    final id = current.graphic.id;
    final color = schedule?.ends.containsKey(id) == true
        ? schedule!.windows[id]!.seconds
        : tail;
    final available = math.min(tail, math.min(color, contiguous));
    final flight = PenTransfer.plan(
      from,
      to,
      current.playbackEnd - available,
      current.playbackEnd,
      settings.size.width,
      settings.videoRate.fps,
      natural: natural,
    );
    if (flight != null) layers[i] = current.withMotion(flight: flight);
  }
  prepareWrists(layers, finishes, natural: natural);
}
