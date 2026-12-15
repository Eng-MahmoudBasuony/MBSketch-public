part of 'connection_clearance.dart';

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
