import 'dart:ui';

import '../../../../core/document/domain/board_action.dart';
import '../../../../core/document/domain/project.dart';
import 'diagram_arrow.dart';

typedef DiagramEdge = ({int layer, int from, int to});

/// Attach only unambiguous, nearby endpoints. Never invent a shortcut from
/// reachability or pair nodes by their names.
List<DiagramEdge> diagramEdges(List<Graphic> graphics, List rows) {
  final nodes = [
    for (final (i, row) in rows.indexed)
      if (row['kind'] == 'sketch' ||
          row['kind'] == 'text' ||
          row['kind'] == 'illustration')
        i,
  ];
  if (nodes.length < 3) return const [];
  int? match(Offset point) {
    final matches = nodes.where((i) {
      final r = graphics[i].rect;
      final near = Offset(
        point.dx.clamp(r.left, r.right),
        point.dy.clamp(r.top, r.bottom),
      );
      return !r.deflate(2).contains(point) && (point - near).distance <= 22;
    });
    return matches.singleOrNull;
  }

  final edges = <DiagramEdge>[];
  for (final (i, g) in graphics.indexed) {
    if (g.sourceJson['FlutterConnection'] != null) continue;
    final arrow = readArrow(rows[i] as Map);
    if (arrow == null) continue;
    final from = match(g.rect.topLeft + arrow.start);
    final to = match(g.rect.topLeft + arrow.tip);
    if (from == null ||
        to == null ||
        from == to ||
        graphics[from].route != null ||
        graphics[to].route != null) {
      continue;
    }
    edges.add((layer: i, from: from, to: to));
  }
  final linked = {
    for (final e in edges) ...[e.from, e.to],
  };
  return linked.length >= 3 ? edges : const [];
}

/// Traverse outward from established nodes, then roots. Closed cycles
/// start at the first authored edge. Never move a layer across speech.
List<int>? diagramOrder(List<DiagramEdge> edges, List<int> counts) {
  final output = <int>[];
  var start = 0;
  for (final count in counts) {
    final end = start + count;
    final pending = edges
        .where((e) => e.layer >= start && e.layer < end)
        .toList();
    final involved = {
      for (final e in pending) ...[e.from, e.to, e.layer],
    };
    if (involved.any((i) => i >= end)) return null;
    final ordered = <int>{};
    bool seen(int i) => i < start || ordered.contains(i);
    while (pending.isNotEmpty) {
      final next =
          pending.where((e) => seen(e.from)).firstOrNull ??
          pending
              .where((e) => !pending.any((p) => p.to == e.from))
              .firstOrNull ??
          pending.first;
      for (final i in [next.from, next.to, next.layer]) {
        if (i >= start) ordered.add(i);
      }
      pending.remove(next);
    }
    final queue = ordered.iterator;
    for (var i = start; i < end; i++) {
      output.add(involved.contains(i) && queue.moveNext() ? queue.current : i);
    }
    start = end;
  }
  return output;
}
