import 'dart:ui';

import '../../../../core/document/domain/project.dart';
import '../narration/video_script.dart';
import 'caption_space.dart';
import 'scene_relation.dart';
import 'scene_connections.dart';
import 'spatial_group.dart';
import 'semantic_scene_graph.dart';

SemanticSceneGraph sceneGraph(
  List<Graphic> nodes,
  List<CaptionSpace> shapes,
  List<ScriptLine> lines,
  Size size, {
  List rows = const [],
}) {
  final graph = SemanticSceneGraph(nodes, {
    for (final s in shapes) s.index: s.inkBounds,
  });
  if (lines.fold<int>(0, (n, line) => n + line.layers) != nodes.length) {
    return graph;
  }
  final gap = size.shortestSide * .04;
  graph.attachArrows(nodes, rows, gap * 1.2);
  var cursor = 0;
  for (final line in lines) {
    final start = cursor;
    cursor += line.layers;
    final relation = sceneRelation(line.text);
    if (start > 0 && !shapes.any((s) => s.index >= start && s.index < cursor)) {
      graph.attachLaterLabels(nodes, start, cursor, line.text, gap);
    }
    if (relation == null) continue;
    final labels = [
      for (var i = start; i < cursor; i++)
        if (nodes[i].text != null && nodes[i].rect.top > size.height * .25) i,
    ];
    final paths = [
      for (final shape in shapes)
        if (shape.index >= start && shape.index < cursor)
          graph.ink[shape.index]!,
    ];
    if (paths.isEmpty || labels.isEmpty) continue;
    paths.sort((a, b) => a.center.dy.compareTo(b.center.dy));
    if (paths.any((p) => graph.ink.values.where((b) => b == p).length != 1)) {
      continue;
    }
    final group = SpatialGroup(nodes, paths, labels, gap, graph);
    switch (relation) {
      case SceneRelation.orbit:
        group.orbit();
      case SceneRelation.sequence:
        group.sequence();
      case SceneRelation.descent:
        group.descent();
      case SceneRelation.measurement:
        group.measurement();
    }
  }
  return graph;
}
