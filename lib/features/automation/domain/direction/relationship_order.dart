import '../../../../core/document/domain/project.dart';
import 'semantic_scene_graph.dart';

/// Finish an object and its labels together. A flow arrow becomes drawable
/// only once both endpoints exist. Unrelated layers retain their slots.
List<int> relationshipOrder(List<Graphic> items, SemanticSceneGraph graph) {
  final original = List.generate(items.length, (i) => i);
  final positions = {for (final (i, g) in items.indexed) g.id: i};
  if (positions.length != items.length) return original;
  final edges = graph.edges
      .where(
        (e) =>
            positions.containsKey(e.from) &&
            positions.containsKey(e.to) &&
            (e.connector == null || positions.containsKey(e.connector)),
      )
      .toList();
  final subjects = <String>{};
  final labels = <String, List<String>>{};
  final links = <ObjectEdge>[];
  for (final e in edges) {
    switch (e.kind) {
      case ObjectRelation.labels:
        (labels[e.to] ??= []).add(e.from);
      case ObjectRelation.measures:
        // An axis is a reference for the plot. Label it after the curve.
        return original;
      case ObjectRelation.flowsTo:
        if (e.connector == null) return original;
        links.add(e);
        subjects.addAll([e.from, e.to]);
      case ObjectRelation.orbits:
      case ObjectRelation.fallsTo:
        subjects.addAll([e.from, e.to]);
    }
  }
  if (subjects.isEmpty || !subjects.any(labels.containsKey)) return original;
  final dependencies = {for (final id in subjects) id: <String>{}};
  for (final edge in edges) {
    if (edge.kind != ObjectRelation.labels) {
      dependencies[edge.to]!.add(edge.from);
    }
  }
  final pending = items.map((g) => g.id).where(subjects.contains).toList();
  final done = <String>{};
  final ordered = <int>[];
  while (pending.isNotEmpty) {
    final id = pending
        .where((id) => done.containsAll(dependencies[id]!))
        .firstOrNull;
    if (id == null) return original;
    pending.remove(id);
    done.add(id);
    ordered.add(positions[id]!);
    for (final label in labels[id] ?? const <String>[]) {
      ordered.add(positions[label]!);
    }
    for (final link in links.where((e) => e.to == id)) {
      ordered.add(positions[link.connector]!);
    }
  }
  final slots = ordered.toSet().toList()..sort();
  if (slots.length != ordered.length) return original;
  final result = [...original];
  for (final (i, slot) in slots.indexed) {
    result[slot] = ordered[i];
  }
  // A paint-order inversion can change the settled image.
  for (final (i, a) in result.indexed) {
    for (final b in result.skip(i + 1)) {
      if (a > b && items[a].rect.overlaps(items[b].rect)) return original;
    }
  }
  return result;
}
