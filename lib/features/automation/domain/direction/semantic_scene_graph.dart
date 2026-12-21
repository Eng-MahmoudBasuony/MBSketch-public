import 'dart:ui';

import '../../../../core/document/domain/project.dart';

typedef LabelTarget = Offset Function(Size ink);

enum ObjectRelation { labels, orbits, flowsTo, fallsTo, measures }

typedef ObjectEdge = ({
  String from,
  String to,
  ObjectRelation kind,
  String? connector,
});

/// Transient, per-scene topology. IDs survive caption fitting and reordering.
/// Each caption has one owner, but an object may have several translations.
final class SemanticSceneGraph {
  SemanticSceneGraph(List<Graphic> graphics, this.ink)
    : ids = [for (final g in graphics) g.id];

  /// Existing editor links take precedence over geometric inference.
  factory SemanticSceneGraph.connected(List<Graphic> layers) {
    final graph = SemanticSceneGraph(layers, const {});
    final indices = {for (final (i, g) in layers.indexed) g.id: i};
    if (indices.length != layers.length) return graph;
    for (final (i, g) in layers.indexed) {
      final link = g.sourceJson['FlutterConnection'];
      if (link is! Map || link['arrow'] != true) continue;
      final from = indices[link['from']], to = indices[link['to']];
      if (from == null || to == null || from == i || to == i) continue;
      graph.link(from, to, ObjectRelation.flowsTo, connector: i);
    }
    return graph;
  }

  final List<String> ids;
  final Map<int, Rect> ink;
  final _edges = <ObjectEdge>{};
  final _owners = <String, String>{};
  final _placements = <String, LabelTarget>{};
  Iterable<ObjectEdge> get edges => _edges;
  String? owner(String id) => _owners[id];

  void link(int from, int to, ObjectRelation kind, {int? connector}) {
    if (from == to || ids[from] == ids[to]) return;
    if (kind == ObjectRelation.labels) {
      if (_owners.containsKey(ids[from])) return;
      _owners[ids[from]] = ids[to];
    }
    _edges.add((
      from: ids[from],
      to: ids[to],
      kind: kind,
      connector: connector == null ? null : ids[connector],
    ));
  }

  void bind(int label, int subject, LabelTarget target) {
    link(label, subject, ObjectRelation.labels);
    if (owner(ids[label]) == ids[subject]) _placements[ids[label]] = target;
  }

  Map<int, LabelTarget> get targets => {
    for (final (i, id) in ids.indexed) i: ?_placements[id],
  };

  // Include only directly related objects at or before this narration cue.
  // Following the full chain would turn every close-up into an overview.
  Rect protect(Rect bounds, List<Graphic> layers, int start, int end) {
    final active = {for (final g in layers.skip(start).take(end - start)) g.id};
    final visible = {
      for (final g in layers.take(end))
        if (g.visible) g.id,
    };
    final related = <String>{};
    for (final edge in edges) {
      if (edge.connector != null && !visible.contains(edge.connector)) continue;
      if (active.contains(edge.connector) ||
          active.contains(edge.from) ||
          active.contains(edge.to)) {
        related.addAll([edge.from, edge.to]);
        if (edge.connector case final id?) related.add(id);
      }
    }
    for (final g in layers.take(end)) {
      if (g.visible && related.contains(g.id)) {
        bounds = bounds.expandToInclude(g.rect);
      }
    }
    return bounds;
  }
}
