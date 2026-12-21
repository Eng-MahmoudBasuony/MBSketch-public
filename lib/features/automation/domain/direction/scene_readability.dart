import '../../../../core/document/domain/board_action.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../../core/rendering/timeline.dart';
import '../auto_fix/repair_guards.dart';
import '../drawing_style.dart';
import '../narration/video_script.dart';
import 'semantic_composition.dart';
import 'semantic_scene_graph.dart';
import 'caption_layout.dart';
import 'caption_space.dart';

/// Run after narration timing and before camera planning. Only simple
/// storyboard paths and editable captions can be repositioned safely.
Future<DoodleProject> composeReadableScenes(
  DoodleProject board,
  ArtworkStore store,
  List<Map<String, Object>> actions,
  bool Function() current, {
  VideoScript? script,
  List rows = const [],
  Map<int, SemanticSceneGraph>? graphs,
}) async {
  final scenes = [...board.scenes];
  final fixed = anchors(board);
  for (final (index, scene) in board.scenes.indexed) {
    if (!current()) throw const EditFailure('STALE_CONTEXT');
    final nodes = [...scene.graphics];
    if (nodes.length > 48 ||
        !nodes.any((g) => g.text != null) ||
        !nodes.any((g) => g.text == null) ||
        nodes.any(
          (g) =>
              !g.visible ||
              g.preDrawn ||
              g.carried ||
              g.rotation != 0 ||
              g.groupId != null ||
              g.route != null ||
              g.sourceJson['FlutterConnection'] != null ||
              (g.text == null &&
                  !(g.svg?.contains('data-mbsketch-reveal="centerline"') ??
                      false)),
        )) {
      continue;
    }
    final plan = await ScenePlan.build(scene, board.settings, store);
    if (!current()) throw const EditFailure('STALE_CONTEXT');
    final shapes = [
      for (final (i, layer) in plan.graphics.indexed)
        if (layer.graphic.text == null) CaptionSpace(layer, index: i),
    ];
    final row = rows.elementAtOrNull(index);
    final graph = sceneGraph(
      nodes,
      shapes,
      script?.scenes.elementAtOrNull(index) ?? const [],
      board.settings.size,
      rows: row is Map && row['layers'] is List ? row['layers'] : const [],
    );
    graphs?[index] = graph;
    final targets = graph.targets;
    // Two overlapping labels may block one another at their old positions.
    // Defer only their mutual check until both proposals have been fitted.
    final deferred = <int, Set<int>>{};
    for (final i in targets.keys) {
      for (final j in targets.keys) {
        if (j > i && nodes[i].rect.overlaps(nodes[j].rect)) {
          (deferred[i] ??= {}).add(j);
        }
      }
    }
    final changes = <int>[];
    final rowTops = <double, double>{};
    for (final (i, layer) in plan.graphics.indexed) {
      final g = layer.graphic;
      if (g.text == null ||
          g.locked ||
          fixed.contains(g.id) ||
          g.isGeneratedSpeechEmphasis ||
          layer.exit != null) {
        continue;
      }
      final next = composeCaption(
        layer,
        board.settings.size,
        shapes,
        deferred.containsKey(i)
            ? [
                for (final (j, node) in nodes.indexed)
                  if (!deferred[i]!.contains(j)) node,
              ]
            : nodes,
        board.settings.hand != 4,
        rowTop: rowTops[g.y],
        targetCenter: targets[i],
      );
      if (next.rect == g.rect) continue;
      final boardSize = board.settings.size;
      final cropped = scene.cameras.where((m) => m.enabled).any((move) {
        final camera = plan.cameraTimeline.resolve(boardSize, move.end);
        final viewport =
            (-camera.translate / camera.scale) & (boardSize / camera.scale);
        return viewport.intersect(next.rect) != next.rect;
      });
      if (cropped) continue;
      rowTops.putIfAbsent(g.y, () => next.y);
      nodes[i] = next;
      changes.add(i + 1);
    }
    if (changes.isEmpty) continue;
    final margin = board.settings.size.shortestSide * captionMargin;
    if (deferred.entries.any(
      (pair) => pair.value.any(
        (j) => nodes[pair.key].rect.inflate(margin).overlaps(nodes[j].rect),
      ),
    )) {
      continue;
    }
    final candidate = scene.copyWith(graphics: nodes);
    if (!stableScene(fixed, scene, candidate)) continue;
    scenes[index] = candidate;
    actions.add({
      'scene': index + 1,
      'action': 'composeCaptions',
      'layers': changes,
    });
  }
  return board.copyWith(scenes: scenes);
}
