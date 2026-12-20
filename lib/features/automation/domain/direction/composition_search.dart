import '../../../../core/document/domain/board_action.dart';
import '../../../../core/document/domain/project.dart';
import '../drawing_style.dart';
import 'composition_candidates.dart';
import 'composition_score.dart';
import 'diagram_layout.dart';
import 'speech_relations.dart';
import 'visual_hierarchy.dart';
import '../narration/video_script.dart';

typedef CompositionChoice = ({
  Scene scene,
  List<Graphic> nodes,
  List<int> order,
  Map<String, Object> report,
});

/// Group each line's related arrows before a trailing caption. Only
/// advance arrows over unrelated art within their own spoken line.
List<int> _adjacent(
  DiagramRequest request,
  List<SpeechLink> links,
  List<int> counts,
) {
  final order = [...request.order];
  final edges = request.edges;
  for (final line in links.map((e) => e.line).toSet()) {
    final group = [
      for (final (i, e) in edges.indexed)
        if (links[i].line == line) e,
    ];
    final ids = group.map((e) => e.layer).toSet();
    final start = counts.take(line).fold<int>(0, (a, b) => a + b);
    final last = order.lastIndexWhere(ids.contains);
    final endpoints = {
      for (final e in group) ...[e.from, e.to],
    };
    final first = order.indexWhere(
      (i) => ids.contains(i) || endpoints.contains(i),
      start,
    );
    final block = order.sublist(first, last + 1);
    // Visit leaf attributes before departing for the next branch.
    for (final e in group) {
      final sibling = group
          .where((a) => a.from == e.from && a.layer < e.layer)
          .firstOrNull;
      if (sibling == null || group.any((a) => a.from == e.to)) continue;
      final at = block.indexOf(sibling.layer);
      if (block.indexOf(e.layer) == at + 2 && block[at + 1] == e.to) {
        block.insert(at + 2, block.removeAt(at));
      }
    }
    bool involved(int i) => ids.contains(i) || endpoints.contains(i);
    order.setRange(first, last + 1, [
      ...block.where(involved),
      ...block.where((i) => !involved(i)),
    ]);
  }
  return order;
}

Future<CompositionChoice?> selectComposition({
  required DiagramRequest request,
  required List<ScriptLine> lines,
  required List<int> counts,
  required List<Graphic> base,
  required List<SpeechLink> links,
  required Map<int, int> index,
  required Set<String> anchors,
  required bool Function() current,
}) async {
  final (:scene, :order, :canvas, :edges) = request;
  final movable = {
    for (final e in links)
      for (final i in [e.from, e.to])
        if (!base[i].carried && !anchors.contains(base[i].id)) i,
  };
  final grouped = emphasizeLabels(base, links, movable, lines, canvas, anchors);
  final primary = grouped ?? base;
  final candidates = alternatives(primary, links, movable, canvas);
  final scores = <Map<String, Object>>[];
  CompositionScore? first, best;
  CompositionChoice? winner;
  double? width;
  var tried = 0;
  final queue = [primary, ...candidates.take(7)];
  final initial = queue.length;
  for (var k = 0; k <= queue.length; k++) {
    if (k == initial && winner == null && grouped != null) {
      queue.add(base);
    }
    if (k == initial && winner != null) {
      queue.addAll(
        refineAlignment(winner.nodes, winner.scene, movable, canvas).take(3),
      );
    }
    if (k == queue.length) break;
    final nodes = queue[k];
    if (nodes != base && !readableGap(nodes, movable)) continue;
    final layers = [...scene.graphics];
    for (final i in movable) {
      layers[index[i]!] = nodes[i];
    }
    final sequence = nodes == primary || nodes == base
        ? order
        : _adjacent(request, links, counts);
    final candidate = (
      scene: scene.copyWith(graphics: layers),
      edges: edges,
      order: sequence,
      canvas: canvas,
    );
    tried++;
    final routed = await routeWithWidths(
      candidate,
      width == null ? [4, 3.2, 2.4] : [width],
      rotation: tried == 1 || edges.length == 1 ? 0 : 1,
    );
    if (!current()) throw const EditFailure('STALE_CONTEXT');
    if (routed == null) continue;
    final link = routed.graphics.firstWhere(
      (g) => g.sourceJson['FlutterConnection'] != null,
    );
    width ??= link.sourceJson['FlutterConnection']['strokeWidth'] as double;
    final score = CompositionScore.measure(routed, canvas);
    first ??= score;

    scores.add(score.report(canvas));
    if (score.bends > first.bends ||
        score.travel > first.travel ||
        (best != null && best.cost(canvas) <= score.cost(canvas))) {
      continue;
    }
    best = score;
    winner = (
      scene: routed,
      nodes: nodes,
      order: sequence,
      report: {'selected': scores.length - 1, 'scores': scores},
    );
  }
  winner?.report['attempts'] = tried;
  return winner;
}
