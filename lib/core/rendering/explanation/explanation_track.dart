import 'dart:math' as math;
import 'dart:ui';

import '../../document/domain/board_action.dart';
import '../../document/domain/explanatory_motion.dart';
import '../timeline.dart';
import 'motion_geometry.dart';
import 'motion_choreography.dart';
import 'motion_paths.dart';
import 'motion_signals.dart';
import 'packet_timing.dart';

typedef _Event = ({double start, double end, MotionDraw paint});

/// A cache scoped to the immutable scene plan. Seeking never advances state.
final class ExplanationTrack {
  ExplanationTrack._();
  static final _cache = Expando<ExplanationTrack>();
  final _events = <String, _Event>{};
  int get length => _events.length;
  static ExplanationTrack? forScene(ScenePlan scene) {
    final raw = scene.scene.sourceJson[explanatoryMotionKey];
    if (raw is! List || raw.isEmpty || raw.length > 48) return null;
    return _cache[scene] ??= _compile(scene, raw);
  }

  static ExplanationTrack _compile(ScenePlan scene, List raw) {
    final track = ExplanationTrack._();
    final layers = {for (final g in scene.graphics) g.graphic.id: g};
    if (layers.length != scene.graphics.length) return track;
    final choreography = MotionChoreography(scene);
    final trips = <String, PacketTiming>{};
    for (final row in raw.whereType<Map>()) {
      final kind = ExplanatoryMotion.values
          .where((k) => k.name == row['kind'])
          .firstOrNull;
      if (kind == null) continue;
      final a = layers[row['from']], b = layers[row['to']];
      final path = layers[row['path']],
          last = layers[row['last']],
          next = layers[row['next']];
      if (a == null ||
          b == null ||
          a == b ||
          last == null ||
          (row.containsKey('next') && next == null)) {
        continue;
      }
      final usesPath =
          kind == ExplanatoryMotion.orbit || kind == ExplanatoryMotion.packet;
      if (usesPath && (path == null || path == a || path == b)) continue;
      final involved = [a, b, ?path];
      if (involved.any(
        (l) =>
            l.centerlineInk == null ||
            l.exit != null ||
            l.graphic.locked ||
            l.graphic.preDrawn ||
            l.graphic.rotation != 0 ||
            l.graphic.groupId != null ||
            l.graphic.text != null ||
            l.artwork.metrics.isEmpty,
      )) {
        continue;
      }
      final ready = involved.map((g) => g.playbackEnd).reduce(math.max);
      if (ready > last.playbackEnd + 1e-7) continue;
      final limit = next?.start ?? scene.duration;
      final orbiting = kind == ExplanatoryMotion.orbit;
      final fullTurn = limit - last.playbackEnd >= 2.38;
      if (orbiting && !fullTurn && next != null) continue;
      final earliest = orbiting && fullTurn
          ? last.playbackEnd + .18
          : ready + .12;
      final window = choreography.schedule(
        kind: kind,
        earliest: earliest,
        handEnd: last.playbackEnd,
        limit: limit,
        fullTurn: fullTurn,
        event: row,
        events: raw,
      );
      final start = window.start;
      if (limit - start < (orbiting ? 1.1 : .45)) continue;
      final trip = kind == ExplanatoryMotion.packet
          ? PacketTiming(
              a.graphic.id,
              b.graphic.id,
              start,
              limit,
              travel: window.travel,
            )
          : null;
      final target = switch (kind) {
        ExplanatoryMotion.orbit => a,
        ExplanatoryMotion.packet => path!,
        _ => b,
      };
      final effect = switch (kind) {
        ExplanatoryMotion.orbit => orbit(
          InkGeometry(a),
          InkGeometry(path!),
          InkGeometry(b),
          fullTurn ? 1.0 : math.min(.75, (limit - start) / 3.2),
        ),
        ExplanatoryMotion.rainfall => rainfall(InkGeometry(b), window.cycles),
        ExplanatoryMotion.packet => packet(
          InkGeometry(a),
          InkGeometry(b),
          InkGeometry(path!),
          trip!,
        ),
        ExplanatoryMotion.frequency => frequency(
          InkGeometry(b),
          restore: next != null,
        ),
      };
      if (effect != null) {
        if (trip != null) trips[target.graphic.id] = trip;
        track._events[target.graphic.id] = (
          start: start,
          end: trip?.arrival ?? limit,
          paint: effect,
        );
      }
    }
    for (final id in trips.keys) {
      final trip = trips[id]!..link(trips.values);
      final event = track._events[id]!;
      track._events[id] = (
        start: event.start,
        end: trip.end,
        paint: event.paint,
      );
    }
    return track;
  }

  bool paint(Canvas canvas, GraphicPlan layer, double time) {
    final event = _events[layer.graphic.id];
    if (event == null || time <= event.start || time > event.end) return false;
    event.paint(canvas, (time - event.start) / (event.end - event.start));
    return true;
  }
}
