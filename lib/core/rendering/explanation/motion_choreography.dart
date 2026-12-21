import 'dart:math' as math;

import '../../document/domain/board_action.dart';
import '../../document/domain/explanatory_motion.dart';
import '../timeline.dart';

typedef MotionWindow = ({double start, double travel, double cycles});

/// Resolve once per plan, in scene seconds. Never move authored keyframes.
final class MotionChoreography {
  MotionChoreography(ScenePlan scene)
    : _layers = scene.graphics,
      _camera = [
        for (final move in scene.scene.cameras)
          if (move.enabled &&
              move.end > move.start &&
              ((move.toZoom / move.fromZoom - 1).abs() >= .03 ||
                  (move.toX - move.fromX).abs() >= 16 ||
                  (move.toY - move.fromY).abs() >= 16))
            (start: move.start, end: move.end),
      ]..sort((a, b) => a.start.compareTo(b.start));

  final List<GraphicPlan> _layers;
  final List<({double start, double end})> _camera;

  MotionWindow schedule({
    required ExplanatoryMotion kind,
    required double earliest,
    required double handEnd,
    required double limit,
    required bool fullTurn,
    required Map event,
    required List events,
  }) {
    final original = (start: earliest, travel: .92, cycles: 5.0);
    if (event['choreography'] != 1) return original;
    final settled = math.max(earliest, handEnd + .07);

    if (kind == ExplanatoryMotion.orbit && !fullTurn) return original;
    final minimum = kind == ExplanatoryMotion.orbit ? 2.2 : .55;
    final transfer = kind == ExplanatoryMotion.packet;
    // All legs need the same origin, even if their arrows finish at different times.
    var start = transfer ? handEnd + .08 : settled;
    for (final move in _camera) {
      if (move.end <= start || move.start >= limit) continue;
      // Let the camera acquire focus before motion. A long orbit may
      // continue through a later pullback.
      if (!transfer && move.start - start >= .55) break;
      start = move.end + .05;
    }
    if (transfer) {
      return _transfer(event, events, start, limit) ??
          _beforeWriting(event, earliest, limit) ??
          original;
    }
    if (limit - start < minimum) return original;
    return (
      start: start,
      travel: .92,
      cycles: ((limit - start) * 1.35).clamp(1.0, 5.0),
    );
  }

  // Short holds cannot fit a whole chain. Use the non-writing interval
  // on a distant object, then let the token wait during the caption.
  MotionWindow? _beforeWriting(Map event, double start, double limit) {
    final ids = {event['from'], event['to'], event['path']};
    final parts = _layers.where((g) => ids.contains(g.graphic.id));
    if (parts.length != 3) return null;
    final lane = parts
        .map((g) => g.graphic.rect)
        .reduce((a, b) => a.expandToInclude(b));
    var end = math.min(limit, start + .92);
    for (final move in _camera) {
      if (move.end > start) end = math.min(end, move.start);
    }
    for (final g in _layers) {
      if (g.playbackEnd <= start || g.start >= end || g.graphic.preDrawn) {
        continue;
      }
      if (g.graphic.text != null ||
          lane.inflate(lane.height * .4).overlaps(g.graphic.rect)) {
        end = g.start - .04;
      }
    }
    if (end - start < .55) return null;
    return (start: start, travel: end - start, cycles: 1.0);
  }

  MotionWindow? _transfer(Map event, List events, double start, double limit) {
    final legs = events
        .whereType<Map>()
        .where(
          (e) =>
              e['kind'] == event['kind'] &&
              e['last'] == event['last'] &&
              e['next'] == event['next'],
        )
        .toList();
    if (legs.length > 1) {
      final sources = <Object?>{}, targets = <Object?>{};
      for (final leg in legs) {
        if (!sources.add(leg['from']) || !targets.add(leg['to'])) return null;
      }
      final first = legs
          .where((e) => !targets.contains(e['from']))
          .singleOrNull;
      if (first == null) return null;
      final ordered = [first];
      while (ordered.length < legs.length) {
        final next = legs
            .where((e) => e['from'] == ordered.last['to'])
            .singleOrNull;
        if (next == null) return null;
        ordered.add(next);
      }
      legs.setAll(0, ordered);
    }
    const wait = .16;
    final travel = math.min(
      .92,
      (limit - start - wait * (legs.length - 1)) / legs.length,
    );
    if (travel < .46) return null;
    return (
      start: start + legs.indexOf(event) * (travel + wait),
      travel: travel,
      cycles: 1.0,
    );
  }
}
