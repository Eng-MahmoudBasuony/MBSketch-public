import '../../../../core/document/domain/board_action.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/voice_clock.dart';
import '../auto_fix/repair_guards.dart';
import '../narration/video_script.dart';
import 'drawing_order.dart';
import 'relationship_order.dart';
import 'semantic_scene_graph.dart';
import 'scene_relation.dart';

/// Only move whole actions on uninterrupted, generated speech clocks.
/// Never displace a pause or a word-specific stroke schedule.
bool _continuous(List<Graphic> group, Set<String> fixed) {
  for (final (i, g) in group.indexed) {
    if (g.locked ||
        fixed.contains(g.id) ||
        g.carried ||
        g.preDrawn ||
        !g.visible ||
        g.groupId != null ||
        g.route != null ||
        g.rotation != 0 ||
        (i > 0 && g.delay.abs() > 1e-8)) {
      return false;
    }
    final clock = VoiceClock.read(g.sourceJson[voiceClockKey], g.duration);
    if (clock == null || clock.spans.length != 1 || clock.knots.isNotEmpty) {
      return false;
    }
  }
  return true;
}

DirectedSequence directVisualStory(
  DoodleProject board,
  List rows,
  VideoScript script,
  Map<int, SemanticSceneGraph> graphs,
  List<Map<String, Object>> plan,
) {
  final scenes = [...board.scenes], revised = [...rows];
  final fixed = anchors(board);
  for (final (index, scene) in board.scenes.indexed) {
    final graph = graphs[index];
    if (graph == null || graph.edges.isEmpty) continue;
    final lines = script.scenes[index];
    final layers = rows[index]['layers'] as List;
    final items = scene.graphics;
    if (layers.length != items.length ||
        lines.length != scene.audioClips.length ||
        lines.fold<int>(0, (n, l) => n + l.layers) != items.length ||
        layers.any((r) => !const {'path', 'text'}.contains(r['kind']))) {
      continue;
    }
    final graphics = [...items], source = [...layers];
    var start = 0;
    var changed = false;
    for (final (line, cue) in lines.indexed) {
      final offset = start;
      start += cue.layers;
      final group = items.sublist(offset, start);
      if (sceneRelation(cue.text) == null || !_continuous(group, fixed)) {
        continue;
      }
      final order = relationshipOrder(group, graph);
      if (order.indexed.every((p) => p.$1 == p.$2)) continue;
      for (final (slot, old) in order.indexed) {
        final g = group[old];
        graphics[offset + slot] = g.delay == group[slot].delay
            ? g
            : g.copyWith(delay: group[slot].delay);
        source[offset + slot] = layers[offset + old];
      }
      changed = true;
      plan.add({
        'action': 'relationshipOrder',
        'scene': index + 1,
        'line': line + 1,
        'sourceLayers': [for (final n in order) offset + n + 1],
      });
    }
    if (!changed) continue;
    scenes[index] = scene.copyWith(graphics: graphics);
    revised[index] = {...rows[index] as Map, 'layers': source};
  }
  return (
    project: board.copyWith(scenes: scenes),
    rows: revised,
    script: script,
  );
}
