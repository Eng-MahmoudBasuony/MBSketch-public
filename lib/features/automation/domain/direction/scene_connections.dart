import 'dart:ui';

import '../../../../core/document/domain/project.dart';
import 'diagram_arrow.dart';
import 'semantic_scene_graph.dart';
import 'speech_relations.dart';
import 'transfer_intent.dart';

extension SceneConnections on SemanticSceneGraph {
  void attachArrows(List<Graphic> nodes, List rows, double reach) {
    if (rows.length != nodes.length) return;
    final arrows = <int, DiagramArrow>{};
    for (final (i, row) in rows.indexed) {
      if (row is! Map || row['value'] is! String) continue;
      if (readArrow(row) case final arrow?) arrows[i] = arrow;
    }
    int? endpoint(Offset point) => ink.keys.where((i) {
      if (arrows.containsKey(i)) return false;
      final box = ink[i]!;
      return box.inflate(reach).contains(point) &&
          !box.deflate(2).contains(point);
    }).singleOrNull;
    for (final entry in arrows.entries) {
      final origin = nodes[entry.key].rect.topLeft;
      final from = endpoint(origin + entry.value.start);
      final to = endpoint(origin + entry.value.tip);
      if (from != null && to != null) {
        link(from, to, ObjectRelation.flowsTo, connector: entry.key);
      }
    }
  }

  /// Later narration can introduce a label for an earlier drawing. Only use
  /// a single nearby candidate. Never jump forward to an undrawn object.
  void attachLaterLabels(
    List<Graphic> nodes,
    int start,
    int end,
    String text,
    double gap,
  ) {
    if (start == 0 || uncertainSpeech(normalizeSpeech(text))) return;
    final connectors = edges
        .map((e) => e.connector)
        .whereType<String>()
        .toSet();
    for (var i = start; i < end; i++) {
      final g = nodes[i];
      if (g.text == null || owner(g.id) != null) continue;
      final subject = ink.keys.where((j) {
        if (j >= start || connectors.contains(ids[j])) return false;
        final b = ink[j]!;
        final dy = g.rect.top - b.bottom;
        return b.height > gap &&
            dy >= 0 &&
            dy <= gap * 3 &&
            (b.center.dx - g.rect.center.dx).abs() < b.width * .4;
      }).singleOrNull;
      if (subject == null) continue;
      final bounds = ink[subject]!;
      bind(
        i,
        subject,
        (size) =>
            Offset(bounds.center.dx, bounds.bottom + gap + size.height / 2),
      );
    }
  }
}

/// Without storyboard rows only geometric adjacency is known. Keep this
/// fallback for imported boards without assigning a direction to a line.
bool connectedRow(
  List<Rect> boxes,
  List<Rect> paths,
  SemanticSceneGraph graph,
) {
  final flows = graph.edges.where((e) => e.kind == ObjectRelation.flowsTo);
  for (var i = 1; i < boxes.length; i++) {
    final left = boxes[i - 1], right = boxes[i];
    final links = paths.where(
      (p) =>
          p.left >= left.right &&
          p.right <= right.left &&
          p.top < left.center.dy &&
          p.bottom > left.center.dy,
    );
    if (links.length != 1) return false;
    if (flows.isEmpty) continue;
    String id(Rect r) =>
        graph.ids[graph.ink.keys.singleWhere((i) => graph.ink[i] == r)];
    final pair = {id(left), id(right)};
    if (!flows.any(
      (e) =>
          e.connector == id(links.single) &&
          pair.contains(e.from) &&
          pair.contains(e.to),
    )) {
      return false;
    }
  }
  return true;
}
