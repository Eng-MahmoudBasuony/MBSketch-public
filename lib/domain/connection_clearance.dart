import 'dart:ui';

import 'package:collection/collection.dart';

/// Preparation-time routing for explicitly opted-in diagram connectors. It uses
/// only coordinates, so project decoding also works on a background isolate.
/// A bounded set of orthogonal corridors is conservative: no route is safer
/// than guessing a curve through an explanatory object.
const maxClearanceRoutingObstacles = 64;
const clearanceConnectionRouting = 'orthogonal-clearance-v1';
// New diagrams reserve complete prior strokes; legacy saved routes retain v1.
const separatedConnectionRouting = 'orthogonal-clearance-v2';
bool isClearanceConnectionRouting(Object? value) =>
    value == clearanceConnectionRouting || value == separatedConnectionRouting;
const maxClearanceRoutingReservations = 128;
const maxClearanceDetourCorridors = 16;
const maxClearanceRouteAlternatives = 8;
const maxClearanceJointAttempts = 128;
// New diagram preparation may choose one of eight deterministic rotations of
// geometric route ownership; pen/layer order is never changed.
const maxClearancePreparationCandidates = 8;
const clearancePreparationOrderKey = 'preparationOrderOffset';
const maxClearanceRoutingScopes = 16;
const clearanceHeadLengthInStrokes = 3.6;
const clearanceHeadHalfWidthInStrokes = 1.6;
const clearanceEndpointRunInStrokes = 4.0;
const clearanceMinimumGapInStrokes = 3.0;
const clearancePortSeparationInStrokes = 5.0;
const maxClearancePortsPerSide = 4;
const perEdgeClearancePorts = 'per-edge-v1';
const maxClearanceGridCoordinates = 160;
const connectionRoutingFailureMessage =
    'The connector has no safe route around the artwork. The change was not applied.';

List<Offset>? routeWithClearance({
  required Rect from,
  required Rect to,
  required List<Rect> obstacles,
  required Rect bounds,
  required double clearance,
  double endpointRun = 0,
  List<Offset> unavailablePorts = const [],
  List<Rect> reservedStrokes = const [],
  int alternative = 0,
  double portSpacing = 0,
  int fromPortsPerSide = 1,
  int toPortsPerSide = 1,
  bool allowExtendedDetours = false,
}) {
  bool valid(Rect rect) =>
      rect.left.isFinite &&
      rect.top.isFinite &&
      rect.right.isFinite &&
      rect.bottom.isFinite &&
      !rect.isEmpty;
  if (alternative < 0 ||
      alternative >= maxClearanceRouteAlternatives ||
      !valid(from) ||
      !valid(to) ||
      !valid(bounds) ||
      !clearance.isFinite ||
      clearance <= 0 ||
      !endpointRun.isFinite ||
      endpointRun < 0 ||
      !portSpacing.isFinite ||
      portSpacing < 0 ||
      unavailablePorts.any((p) => !p.dx.isFinite || !p.dy.isFinite) ||
      fromPortsPerSide < 1 ||
      fromPortsPerSide > maxClearancePortsPerSide ||
      toPortsPerSide < 1 ||
      toPortsPerSide > maxClearancePortsPerSide ||
      from == to ||
      reservedStrokes.length > maxClearanceRoutingReservations ||
      reservedStrokes.any((r) => !valid(r)) ||
      obstacles.length > maxClearanceRoutingObstacles ||
      obstacles.any((r) => !valid(r))) {
    return null;
  }
  final blocked = [
    for (final r in {from, to, ...obstacles, ...reservedStrokes})
      if (r.inflate(clearance).overlaps(bounds)) r.inflate(clearance),
  ];
  List<({Offset point, Offset outward})> ports(Rect r, int count) {
    final expanded = r.inflate(clearance);
    return [
          for (var slot = 1; slot <= count; slot++) ...[
            (
              point: Offset(
                expanded.left,
                r.top + r.height * slot / (count + 1),
              ),
              outward: const Offset(-1, 0),
            ),
            (
              point: Offset(
                expanded.right,
                r.top + r.height * slot / (count + 1),
              ),
              outward: const Offset(1, 0),
            ),
            (
              point: Offset(
                r.left + r.width * slot / (count + 1),
                expanded.top,
              ),
              outward: const Offset(0, -1),
            ),
            (
              point: Offset(
                r.left + r.width * slot / (count + 1),
                expanded.bottom,
              ),
              outward: const Offset(0, 1),
            ),
          ],
        ]
        .where(
          (port) => unavailablePorts.every(
            (used) => (used - port.point).distance >= portSpacing,
          ),
        )
        .toList();
  }

  final xs = <double>{
    bounds.left,
    bounds.right,
    for (final r in blocked) ...[r.left, r.right],
  };
  final ys = <double>{
    bounds.top,
    bounds.bottom,
    for (final r in blocked) ...[r.top, r.bottom],
  };
  List<Offset>? best;
  var bestCost = double.infinity;
  final alternatives = <String, ({double cost, List<Offset> points})>{};
  void consider(List<Offset> raw, Offset fromOutward, Offset toOutward) {
    final points = <Offset>[];
    for (final p in raw) {
      if (points.isEmpty || p != points.last) points.add(p);
      if (points.length >= 3) {
        final a = points[points.length - 3];
        final b = points[points.length - 2];
        if ((a.dx == b.dx && b.dx == p.dx) || (a.dy == b.dy && b.dy == p.dy)) {
          points.removeAt(points.length - 2);
        }
      }
    }
    if (points.length < 2 ||
        points.first == points.last ||
        points.any(
          (p) =>
              p.dx < bounds.left ||
              p.dx > bounds.right ||
              p.dy < bounds.top ||
              p.dy > bounds.bottom,
        )) {
      return;
    }
    if ((points[1] - points.first).distance < endpointRun ||
        (points.last - points[points.length - 2]).distance < endpointRun) {
      return;
    }
    bool follows(Offset step, Offset direction) =>
        step.dx * direction.dy == step.dy * direction.dx &&
        step.dx * direction.dx + step.dy * direction.dy > 0;
    if (!follows(points[1] - points.first, fromOutward) ||
        !follows(points[points.length - 2] - points.last, toOutward)) {
      return;
    }
    var cost = (points.length - 2) * clearance;
    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1], b = points[i];
      if (blocked.any((r) => segmentCrossesInterior(a, b, r))) return;
      cost += (b - a).distance;
    }
    if (alternative > 0) {
      final key = points.map((p) => '${p.dx},${p.dy}').join(';');
      if (!alternatives.containsKey(key)) {
        if (alternatives.length < maxClearanceRouteAlternatives) {
          alternatives[key] = (cost: cost, points: List.unmodifiable(points));
        } else {
          final worst = alternatives.entries.reduce(
            (a, b) =>
                a.value.cost > b.value.cost ||
                    (a.value.cost == b.value.cost && a.key.compareTo(b.key) > 0)
                ? a
                : b,
          );
          if (cost < worst.value.cost ||
              (cost == worst.value.cost && key.compareTo(worst.key) < 0)) {
            alternatives.remove(worst.key);
            alternatives[key] = (cost: cost, points: List.unmodifiable(points));
          }
        }
      }
    }
    if (cost < bestCost) {
      best = List.unmodifiable(points);
      bestCost = cost;
    }
  }

  for (final source in ports(from, fromPortsPerSide)) {
    for (final target in ports(to, toPortsPerSide)) {
      final a = source.point, b = target.point;
      void candidate(List<Offset> points) =>
          consider(points, source.outward, target.outward);
      candidate([a, Offset(b.dx, a.dy), b]);
      candidate([a, Offset(a.dx, b.dy), b]);
      for (final x in xs) {
        candidate([a, Offset(x, a.dy), Offset(x, b.dy), b]);
      }
      for (final y in ys) {
        candidate([a, Offset(a.dx, y), Offset(b.dx, y), b]);
      }
    }
  }
  if (best == null && (reservedStrokes.isNotEmpty || allowExtendedDetours)) {
    // A dense board or previously reserved route can require two corridors,
    // even for the first connection. Legacy callers keep their old search;
    // v2 opts in only after the established candidates fail. Bound the product.
    List<double> corridors(Set<double> values, double a, double b) {
      final ordered = values.toList()..sort();
      final nearby = ordered.toList()
        ..sort((x, y) {
          double distance(double v) => (v - a).abs() + (v - b).abs();
          final c = distance(x).compareTo(distance(y));
          return c == 0 ? x.compareTo(y) : c;
        });
      return {
        ordered.first,
        ordered.last,
        ...nearby.take(maxClearanceDetourCorridors - 2),
      }.toList()..sort();
    }

    for (final source in ports(from, fromPortsPerSide)) {
      for (final target in ports(to, toPortsPerSide)) {
        final a = source.point, b = target.point;
        for (final x in corridors(xs, a.dx, b.dx)) {
          for (final y in corridors(ys, a.dy, b.dy)) {
            consider(
              [a, Offset(x, a.dy), Offset(x, y), Offset(b.dx, y), b],
              source.outward,
              target.outward,
            );
            consider(
              [a, Offset(a.dx, y), Offset(x, y), Offset(x, b.dy), b],
              source.outward,
              target.outward,
            );
          }
        }
      }
    }
  }
  if (best == null && allowExtendedDetours) {
    final sources = ports(from, fromPortsPerSide);
    final targets = ports(to, toPortsPerSide);
    for (final route in _clearanceGridPaths(
      blocked: blocked,
      bounds: bounds,
      sources: sources,
      targets: targets,
      endpointRun: endpointRun,
      turnCost: clearance,
    )) {
      consider(
        route.points,
        sources[route.source].outward,
        targets[route.target].outward,
      );
    }
  }
  if (alternative == 0) return best;
  final ranked = alternatives.values.toList()
    ..sort((a, b) => a.cost.compareTo(b.cost));
  return alternative < ranked.length ? ranked[alternative].points : null;
}

/// A bounded visibility grid is needed when a first route must go around
/// several staggered panels. Existing saved routing policies never enter it.
/// Rect edges make every adjacent grid segment either wholly clear or blocked;
/// no pixel sampling, diagonal corner cutting or reduced clearance is used.
List<({List<Offset> points, int source, int target})> _clearanceGridPaths({
  required List<Rect> blocked,
  required Rect bounds,
  required List<({Offset point, Offset outward})> sources,
  required List<({Offset point, Offset outward})> targets,
  required double endpointRun,
  required double turnCost,
}) {
  bool inside(Offset p) =>
      p.dx >= bounds.left &&
      p.dx <= bounds.right &&
      p.dy >= bounds.top &&
      p.dy <= bounds.bottom;
  bool clear(Offset a, Offset b) =>
      inside(a) &&
      inside(b) &&
      !blocked.any((r) => segmentCrossesInterior(a, b, r));
  final sourceGates = [
    for (final p in sources) p.point + p.outward * endpointRun,
  ];
  final targetGates = [
    for (final p in targets) p.point + p.outward * endpointRun,
  ];
  final xs = <double>{
    bounds.left,
    bounds.right,
    for (final r in blocked) ...[r.left, r.right],
    for (final p in [...sourceGates, ...targetGates]) p.dx,
  }.where((v) => v >= bounds.left && v <= bounds.right).toList()..sort();
  final ys = <double>{
    bounds.top,
    bounds.bottom,
    for (final r in blocked) ...[r.top, r.bottom],
    for (final p in [...sourceGates, ...targetGates]) p.dy,
  }.where((v) => v >= bounds.top && v <= bounds.bottom).toList()..sort();
  if (xs.length > maxClearanceGridCoordinates ||
      ys.length > maxClearanceGridCoordinates) {
    return const [];
  }
  final width = xs.length, count = width * ys.length;
  Offset point(int node) => Offset(xs[node % width], ys[node ~/ width]);
  int node(Offset p) => ys.indexOf(p.dy) * width + xs.indexOf(p.dx);
  final distance = List<double>.filled(count * 2, double.infinity);
  final parents = List<int>.filled(count * 2, -1);
  final origins = List<int>.filled(count * 2, -1);
  final heap = HeapPriorityQueue<({int state, double cost})>((a, b) {
    final order = a.cost.compareTo(b.cost);
    return order == 0 ? a.state.compareTo(b.state) : order;
  });
  for (var i = 0; i < sources.length; i++) {
    if (!clear(sources[i].point, sourceGates[i])) continue;
    final state =
        node(sourceGates[i]) * 2 + (sources[i].outward.dx == 0 ? 1 : 0);
    if (endpointRun >= distance[state]) continue;
    distance[state] = endpointRun;
    origins[state] = i;
    heap.add((state: state, cost: endpointRun));
  }
  final goals = <int, List<int>>{};
  for (var i = 0; i < targets.length; i++) {
    if (clear(targetGates[i], targets[i].point)) {
      goals.putIfAbsent(node(targetGates[i]), () => []).add(i);
    }
  }
  final edges = <(int, int), bool>{};
  final result = <({List<Offset> points, int source, int target})>[];
  var expanded = 0;
  while (heap.isNotEmpty && expanded < count * 2) {
    final current = heap.removeFirst();
    if (current.cost != distance[current.state]) continue;
    expanded++;
    final here = current.state ~/ 2, a = point(here);
    for (final target in goals[here] ?? <int>[]) {
      final path = <Offset>[];
      for (var state = current.state; state >= 0; state = parents[state]) {
        path.add(point(state ~/ 2));
      }
      final source = origins[current.state];
      result.add((
        points: [
          sources[source].point,
          ...path.reversed,
          targets[target].point,
        ],
        source: source,
        target: target,
      ));
      if (result.length >= maxClearanceRouteAlternatives * 2) return result;
    }
    final x = here % width, y = here ~/ width;
    for (final next in [
      if (x > 0) here - 1,
      if (x + 1 < width) here + 1,
      if (y > 0) here - width,
      if (y + 1 < ys.length) here + width,
    ]) {
      final key = here < next ? (here, next) : (next, here);
      final b = point(next);
      if (!edges.putIfAbsent(key, () => clear(a, b))) continue;
      final axis = a.dy == b.dy ? 0 : 1;
      final state = next * 2 + axis;
      final cost =
          current.cost +
          (b - a).distance +
          (axis == current.state % 2 ? 0 : turnCost);
      if (cost >= distance[state]) continue;
      distance[state] = cost;
      parents[state] = current.state;
      origins[state] = origins[current.state];
      heap.add((state: state, cost: cost));
    }
  }
  return result;
}

/// Touching an inflated obstacle boundary is permitted; its interior is not.
/// Original object ink remains at least the requested clearance away.
bool segmentCrossesInterior(Offset a, Offset b, Rect rect) {
  final left = a.dx < b.dx ? a.dx : b.dx;
  final right = a.dx > b.dx ? a.dx : b.dx;
  final top = a.dy < b.dy ? a.dy : b.dy;
  final bottom = a.dy > b.dy ? a.dy : b.dy;
  if (a.dy == b.dy) {
    return a.dy > rect.top &&
        a.dy < rect.bottom &&
        right > rect.left &&
        left < rect.right;
  }
  if (a.dx == b.dx) {
    return a.dx > rect.left &&
        a.dx < rect.right &&
        bottom > rect.top &&
        top < rect.bottom;
  }
  return true;
}
