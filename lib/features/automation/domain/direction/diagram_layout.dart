import 'dart:ui';

import 'package:flutter/foundation.dart' show compute;

import '../../../../core/document/domain/board_action.dart';
import '../../../../core/document/domain/connection_clearance.dart';
import '../../../../core/document/domain/graphic_connections.dart';
import '../../../../core/document/domain/project.dart';
import '../drawing_style.dart';
import '../narration/video_script.dart';
import 'diagram_graph.dart';

typedef DiagramRequest = ({
  Scene scene,
  List<DiagramEdge> edges,
  List<int> order,
  Size canvas,
});

Future<Scene?> routeDiagram(DiagramRequest request) =>
    routeWithWidths(request, [4.0, 3.2, 2.4]);

Future<Scene?> routeWithWidths(
  DiagramRequest request,
  List<double> widths, {
  int rotation = 0,
}) => compute(_route, (request, widths, rotation));

Scene? _route((DiagramRequest, List<double>, int) input) {
  final (request, widths, rotation) = input;
  final graphics = request.scene.graphics;
  for (final stroke in widths) {
    final updated = [...graphics];
    for (final edge in request.edges) {
      final g = graphics[edge.layer];
      final from = graphics[edge.from], to = graphics[edge.to];
      final metadata = {...g.sourceJson};
      if (!from.carried || !to.carried) metadata.remove(boardKeepKey);
      updated[edge.layer] = g.copyWith(
        sourceJson: {
          ...metadata,
          'FlutterConnection': {
            if (rotation > 0) clearancePreparationOrderKey: rotation,
            'from': from.id,
            'to': to.id,
            'arrow': true,
            boardArrowKey: true,
            'routing': separatedConnectionRouting,
            'portPolicy': perEdgeClearancePorts,
            'stroke':
                '#${g.color.toRadixString(16).padLeft(8, '0').substring(2)}',
            'strokeWidth': stroke,
            'gap': stroke * 4,
            'bounds': [0, 0, request.canvas.width, request.canvas.height],
          },
        },
      );
    }
    final scene = request.scene.copyWith(
      graphics: [for (final i in request.order) updated[i]],
    );
    if (!hasUnsafeClearanceConnection([scene])) return scene;
  }
  return null;
}

/// Plan a scene atomically. Do not keep a partial route when another edge
/// cannot fit or when its target belongs to a later narration line.
Future<({DoodleProject project, List rows})> layoutDiagrams(
  DoodleProject project,
  List rows,
  VideoScript? script,
  List<Map<String, Object>> plan,
  bool Function() current,
) async {
  final scenes = [...project.scenes], adjusted = [...rows];
  for (final (i, scene) in scenes.indexed) {
    final graphics = scene.graphics;
    final layers = rows[i]['layers'] as List;
    final edges = diagramEdges(graphics, layers);
    if (edges.isEmpty) continue;
    final counts =
        script?.scenes[i].map((line) => line.layers).toList() ??
        [graphics.length];
    final order = diagramOrder(edges, counts);
    final routed = order == null
        ? null
        : await routeDiagram((
            scene: scene,
            edges: edges,
            order: order,
            canvas: project.settings.size,
          ));
    if (!current()) throw const EditFailure('STALE_CONTEXT');
    if (routed == null || order == null) {
      plan.add({
        'scene': i + 1,
        'action': 'preserve',
        'reason': order == null ? 'speechBoundary' : 'noClearRoute',
      });
      continue;
    }
    scenes[i] = routed;
    adjusted[i] = {
      ...rows[i] as Map,
      'layers': [for (final j in order) layers[j]],
    };
    plan.add({
      'scene': i + 1,
      'action': 'diagram',
      'order': [for (final j in order) j + 1],
      'links': [
        for (final e in edges)
          {'from': e.from + 1, 'to': e.to + 1, 'layer': e.layer + 1},
      ],
    });
  }
  return (project: project.copyWith(scenes: scenes), rows: adjusted);
}
