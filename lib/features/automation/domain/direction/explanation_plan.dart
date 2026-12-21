import '../../../../core/document/domain/explanatory_motion.dart';
import '../../../../core/document/domain/project.dart';
import '../narration/video_script.dart';
import 'scene_relation.dart';
import 'semantic_scene_graph.dart';
import 'transfer_intent.dart';

/// Save references, never rendered frames or a second animation clock.
DoodleProject planExplanations(
  DoodleProject board,
  VideoScript script,
  Map<int, SemanticSceneGraph> graphs,
  List<Map<String, Object>> actions,
) {
  final scenes = [...board.scenes];
  for (final (i, scene) in board.scenes.indexed) {
    final graph = graphs[i];
    if (graph == null || graph.edges.isEmpty) continue;
    final lines = script.scenes[i];
    if (lines.fold<int>(0, (count, line) => count + line.layers) !=
        scene.graphics.length) {
      continue;
    }
    final events = <Map<String, Object>>[];
    var start = 0;
    for (final line in lines) {
      final end = start + line.layers;
      final items = scene.graphics.sublist(start, end);
      start = end;
      final ids = {
        for (final g in items)
          if (!g.locked && g.visible) g.id,
      };
      final relation = sceneRelation(line.text);
      if (relation == null) continue;
      final edges = graph.edges.where(
        (e) =>
            ids.contains(e.from) &&
            ids.contains(e.to) &&
            (e.connector == null || ids.contains(e.connector)),
      );
      for (final e in edges) {
        final kind = switch ((relation, e.kind)) {
          (SceneRelation.orbit, ObjectRelation.orbits) =>
            ExplanatoryMotion.orbit,
          (SceneRelation.sequence, ObjectRelation.flowsTo) =>
            ExplanatoryMotion.packet,
          (SceneRelation.descent, ObjectRelation.fallsTo)
              when edges.any(
                (next) => next.kind == e.kind && next.from == e.to,
              ) =>
            ExplanatoryMotion.rainfall,
          (SceneRelation.measurement, ObjectRelation.measures)
              when _increasingFrequency(line.text) =>
            ExplanatoryMotion.frequency,
          _ => null,
        };
        if (kind == null) continue;
        if ((kind == ExplanatoryMotion.orbit ||
                kind == ExplanatoryMotion.packet) &&
            e.connector == null) {
          continue;
        }
        events.add({
          'kind': kind.name,
          'choreography': 1,
          'from': e.from,
          'to': e.to,
          if (e.connector != null) 'path': e.connector!,
          'last': items.last.id,
          if (end < scene.graphics.length) 'next': scene.graphics[end].id,
        });
      }
    }
    if (events.isEmpty) continue;
    scenes[i] = scene.copyWith(
      sourceJson: {...scene.sourceJson, explanatoryMotionKey: events},
    );
    actions.add({
      'scene': i + 1,
      'action': 'explanatoryMotion',
      'effects': [for (final e in events) e['kind']!],
    });
  }
  return board.copyWith(scenes: scenes);
}

bool _increasingFrequency(String text) {
  final words = normalizeSpeech(text);
  if (RegExp(r'ينخفض|يقل|انخفض|lower|decreas|ثابت|سعة|amplitude|constant')
      .hasMatch(words)) {
    return false;
  }
  return RegExp(
    r'(?:يزداد|زاد|تزيد|يزيد|زيادة|رفع) (?:ال)?تردد|'
    r'(?:ال)?تردد(?: الصوت| الموجة)? (?:اعلي|يزداد|يزيد|زاد)|'
    r'(?:higher|increas(?:e|es|ed|ing)) (?:the )?frequency|'
    r'frequency (?:is |gets )?(?:higher|increases|increasing|rises)',
  ).hasMatch(words);
}
