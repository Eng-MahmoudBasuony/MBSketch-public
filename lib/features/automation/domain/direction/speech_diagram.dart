import '../../../../core/document/domain/board_action.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/pen_pacing.dart';
import '../narration/video_script.dart';
import '../video_storyboard.dart';
import 'diagram_arrow.dart';
import 'diagram_graph.dart';
import 'composition_search.dart';
import 'drawing_order.dart';
import 'speech_layout.dart';
import 'speech_relations.dart';

Future<DirectedSequence> composeSpeech(
  DirectedSequence input,
  List<Map<String, Object>> plan,
  bool Function() current,
) async {
  final (:project, :rows, :script) = input;
  final scenes = [...project.scenes], adjusted = [...rows];
  final lines = [
    for (final scene in script.scenes)
      [
        for (final l in scene) {'text': l.text, 'layers': l.layers},
      ],
  ];
  final anchors = {
    for (final scene in scenes)
      for (final g in scene.graphics)
        if (g.sourceJson[boardKeepKey] case final String id) id,
  };
  var changed = false;
  for (final (i, scene) in scenes.indexed) {
    final layers = rows[i]['layers'] as List;
    final graphics = scene.graphics;
    if (graphics.indexed.any((item) {
      final (j, g) = item;
      return g.route != null ||
          g.sourceJson['FlutterConnection'] != null ||
          (layers[j]['kind'] == 'path' &&
              (!g.carried || readArrow(layers[j] as Map) != null));
    })) {
      continue;
    }
    final links = speechRelations(script.scenes[i], {
      for (final (j, g) in graphics.indexed)
        if (layers[j]['kind'] != 'path') j: g.name,
    });
    if (links.isEmpty) continue;
    void preserve(String reason) =>
        plan.add({'scene': i + 1, 'action': 'preserve', 'reason': reason});
    if (graphics.length + links.length > VideoStoryboard.maxLayers) {
      preserve('layerBudget');
      continue;
    }
    final canvas = project.settings.size;
    final placed = placeSpeechNodes(graphics, links, canvas, anchors: anchors);
    if (placed == null) {
      preserve('noSpace');
      continue;
    }
    final output = <Graphic>[],
        source = <Map>[],
        counts = <int>[],
        edges = <DiagramEdge>[];
    final index = <int, int>{};
    var cursor = 0;
    for (final (line, cue) in script.scenes[i].indexed) {
      final start = output.length;
      for (var n = 0; n < cue.layers; n++) {
        index[cursor] = output.length;
        output.add(placed[cursor]);
        source.add(layers[cursor++] as Map);
      }
      for (final link in links.where((e) => e.line == line)) {
        edges.add((
          layer: output.length,
          from: index[link.from]!,
          to: index[link.to]!,
        ));
        output.add(
          Graphic(
            name: 'Path',
            color: placed[link.from].color,
            sourceJson: const {penPacingKey: true},
          ),
        );
        source.add({'kind': 'path'});
      }
      counts.add(output.length - start);
    }
    final order = diagramOrder(edges, counts)!;
    final choice = await selectComposition(
      request: (
        scene: scene.copyWith(graphics: output),
        edges: edges,
        order: order,
        canvas: canvas,
      ),
      base: placed,
      lines: script.scenes[i],
      links: links,
      counts: counts,
      index: index,
      anchors: anchors,
      current: current,
    );
    final routed = choice?.scene;
    if (choice == null || routed == null) {
      preserve('noClearRoute');
      continue;
    }
    scenes[i] = routed;
    adjusted[i] = {
      ...rows[i] as Map,
      'layers': [for (final j in choice.order) source[j]],
    };
    for (final (j, count) in counts.indexed) {
      lines[i][j]['layers'] = count;
    }
    plan.add({
      'scene': i + 1,
      'action': 'scriptDiagram',
      'composition': choice.report,
      'links': [
        for (final e in links)
          {'from': e.from + 1, 'to': e.to + 1, 'line': e.line + 1},
      ],
      'placements': [
        for (final j in {
          for (final e in links) ...[e.from, e.to],
        })
          {'layer': j + 1, 'x': choice.nodes[j].x, 'y': choice.nodes[j].y},
      ],
    });
    changed = true;
  }
  if (!changed) return input;
  final updated = VideoScript.parse({
    'voice': script.voice,
    'title': script.title,
    'scenes': lines,
  }, adjusted);
  return (
    project: project.copyWith(scenes: scenes),
    rows: adjusted,
    script: updated,
  );
}
