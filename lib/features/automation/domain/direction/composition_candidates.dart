import 'dart:math';
import 'dart:ui';

import '../../../../core/document/domain/connection_clearance.dart';
import '../../../../core/document/domain/project.dart';
import 'speech_relations.dart';

/// Try both a tighter grouping and alignment with the actual router slots.
/// Keep the geometry of all continuity anchors and unrelated layers.
Iterable<List<Graphic>> alternatives(
  List<Graphic> base,
  List<SpeechLink> links,
  Set<int> movable,
  Size canvas,
) sync* {
  if (movable.isEmpty) return;
  final center =
      movable.map((i) => base[i].rect.center).reduce((a, b) => a + b) /
      movable.length.toDouble();
  final bounds = (Offset.zero & canvas).deflate(8);
  bool fits(List<Graphic> nodes, int i, Rect r) =>
      bounds.contains(r.topLeft) &&
      bounds.contains(r.bottomRight) &&
      !nodes.indexed.any(
        (item) => item.$1 != i && item.$2.rect.overlaps(r.inflate(10)),
      );

  final compact = [...base];
  for (final i in movable) {
    final g = base[i];
    final r = g.rect.shift((center - g.rect.center) * .16);
    if (fits(compact, i, r)) compact[i] = g.copyWith(x: r.left, y: r.top);
  }
  if (movable.any((i) => compact[i] != base[i])) yield compact;

  final degree = <int, int>{};
  for (final e in links) {
    for (final i in [e.from, e.to]) {
      degree[i] = min(maxClearancePortsPerSide, (degree[i] ?? 0) + 1);
    }
  }
  final snaps = <({int i, Offset delta})>[];
  for (final e in links) {
    final i = movable.contains(e.to) ? e.to : e.from;
    if (!movable.contains(i)) continue;
    final j = i == e.to ? e.from : e.to;
    final a = base[i].rect, b = base[j].rect;
    final horizontal =
        (a.center.dx - b.center.dx).abs() > (a.center.dy - b.center.dy).abs();
    double slot(Rect r, int id, int k) => horizontal
        ? r.top + r.height * k / (degree[id]! + 1)
        : r.left + r.width * k / (degree[id]! + 1);
    for (var p = 1; p <= degree[i]!; p++) {
      for (var q = 1; q <= degree[j]!; q++) {
        final shift = slot(b, j, q) - slot(a, i, p);
        final delta = horizontal ? Offset(0, shift) : Offset(shift, 0);
        if (shift.abs() > .01 &&
            shift.abs() < canvas.shortestSide * .12 &&
            fits(base, i, a.shift(delta))) {
          snaps.add((i: i, delta: delta));
        }
      }
    }
  }
  snaps.sort((a, b) => a.delta.distance.compareTo(b.delta.distance));
  final seen = <(int, Offset)>{};
  for (final snap in snaps) {
    final (:i, :delta) = snap;
    if (!seen.add((i, delta))) continue;
    final g = base[i];
    yield [...base]..[i] = g.copyWith(x: g.x + delta.dx, y: g.y + delta.dy);
  }
}

/// A crowded port can fall back to a different slot. Use the resolved
/// endpoints for one final pass, without moving either fixed anchor.
Iterable<List<Graphic>> refineAlignment(
  List<Graphic> nodes,
  Scene routed,
  Set<int> movable,
  Size canvas,
) sync* {
  final byId = {for (final i in movable) nodes[i].id: i};
  final bounds = (Offset.zero & canvas).deflate(8);
  for (final g in routed.graphics) {
    final link = g.sourceJson['FlutterConnection'];
    if (link == null) continue;
    final path = link['resolvedPath'] as List;
    if (path.length != 4) continue;
    final from = byId[link['from']], to = byId[link['to']];
    final i = from ?? to;
    if (i == null) continue;
    final horizontal = path[0][1] == path[1][1];
    final axis = horizontal ? 1 : 0;
    final shift =
        ((path.last[axis] as num) - (path.first[axis] as num)).toDouble() *
        (from == null ? -1 : 1);
    final node = nodes[i];
    if (shift.abs() > (horizontal ? node.height : node.width) / 2) continue;
    final rect = node.rect.shift(
      horizontal ? Offset(0, shift) : Offset(shift, 0),
    );
    if (!bounds.contains(rect.topLeft) || !bounds.contains(rect.bottomRight)) {
      continue;
    }
    if (nodes.indexed.any(
      (e) => e.$1 != i && e.$2.rect.overlaps(rect.inflate(10)),
    )) {
      continue;
    }
    // Cancel subtraction noise at coincident ports. The native router
    // requires exact alignment before collapsing a pair of elbows.
    double stable(double v) => (v * 1e9).round() / 1e9;
    yield [...nodes]
      ..[i] = node.copyWith(
        x: horizontal ? node.x : stable(rect.left),
        y: horizontal ? stable(rect.top) : node.y,
      );
  }
}
