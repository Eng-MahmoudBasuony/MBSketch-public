import '../../../../core/document/domain/board_action.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../../core/rendering/timeline.dart';
import '../../../../core/rendering/trace_finish.dart';
import '../../../../core/document/domain/graphic_connections.dart';
import '../drawing_style.dart';
import 'separate_artwork.dart';
import 'storyboard_sketch.dart';

/// Expand after speech alignment. Each drawing inherits just its source
/// layer's speaking windows, including pauses, without moving later cues.
Future<DoodleProject> drawIllustrations(
  DoodleProject video,
  List rows,
  ArtworkStore store,
  bool Function() current,
) async {
  final scenes = [...video.scenes];
  var changed = false;
  for (final (index, scene) in video.scenes.indexed) {
    final layers = rows[index]['layers'] as List;
    final targets = [
      for (final (i, row) in layers.indexed)
        if (!scene.graphics[i].preDrawn &&
            (row['kind'] == 'illustration' ||
                row['kind'] == StoryboardSketch.kind))
          i,
    ];
    final hasSketch = layers.any((row) => row['kind'] == StoryboardSketch.kind);
    if (targets.isEmpty && !hasSketch) continue;
    final plan = targets.isEmpty
        ? null
        : await ScenePlan.build(scene, video.settings, store);
    var graphics = scene.graphics;
    final endpoints = <String, String>{};
    // Work backwards so the authored indices stay valid across expansions.
    for (final i in targets.reversed) {
      if (!current()) throw const EditFailure('STALE_CONTEXT');
      final row = layers[i] as Map;
      final sketch = row['kind'] == StoryboardSketch.kind;
      final trace = await separateArtwork(
        plan!.graphics[i],
        store,
        video.settings,
        {'separate': 'local', if (sketch) 'color': row['color']},
        current,
        null,
        balanceColor: true,
        guide: sketch ? StoryboardSketch.guide(row) : null,
      );
      final finish = trace.layers.last;
      if (finish.sourceJson[traceFinishKey] == true) {
        endpoints[graphics[i].id] = finish.id;
      }
      graphics = expandTrace(graphics, i, trace.layers);
    }
    if (hasSketch) {
      graphics = [
        for (final g in graphics)
          g.copyWith(sourceJson: {...g.sourceJson, sketchHandKey: true}),
      ];
    }
    if (endpoints.isNotEmpty) {
      graphics = [for (final g in graphics) _attachToFinish(g, endpoints)];
    }
    scenes[index] = scene.copyWith(graphics: graphics);
    changed = true;
  }
  return changed ? video.copyWith(scenes: scenes) : video;
}

/// Guide bounds can be narrower than the subject. Keep native connections
/// anchored to the full colored artwork after the guides have been inserted.
Graphic _attachToFinish(Graphic graphic, Map<String, String> finishes) {
  final link = graphic.sourceJson['FlutterConnection'];
  if (link is! Map || link[boardArrowKey] != true) return graphic;
  final from = link['from'] as String, to = link['to'] as String;
  if (!finishes.containsKey(from) && !finishes.containsKey(to)) return graphic;
  return graphic.copyWith(
    sourceJson: remapGraphicConnections(graphic, {
      from: finishes[from] ?? from,
      to: finishes[to] ?? to,
    }),
  );
}
