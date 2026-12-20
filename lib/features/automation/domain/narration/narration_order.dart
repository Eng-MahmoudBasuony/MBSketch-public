import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../../core/rendering/narration_paint_order.dart';
import '../../../../core/rendering/timeline.dart';
import '../../../../core/rendering/trace_finish.dart';
import '../../../scene_sync/domain/sync_document.dart';
import '../drawing_style.dart';
import 'narration_services.dart';
import 'split_centerline.dart';
import 'spoken_terms.dart';
import 'word_targets.dart';

class NarrationOrder {
  const NarrationOrder(this.plan, this.targets, this.details);
  final ScenePlan plan;
  final WordTargets targets;
  final Map<String, Object> details;

  static Future<NarrationOrder> build(
    ScenePlan original,
    ProjectSettings settings,
    WordTargets targets,
    ArtworkStore store,
    bool Function() current,
  ) async {
    final links = <Target, SpeechWord>{};
    final pieces = <String, List<DrawingPart>>{};
    final times = <String, double>{};
    final playback = <Graphic>[];
    final sources = <Map<String, Object>>[];
    for (final layer in original.graphics) {
      final id = layer.graphic.id;
      final cues = targets.visual.entries.where((e) => e.key.id == id).toList();
      final parts = splitCenterline(layer, cues.map((e) => e.key.stroke));
      pieces[id] = parts;
      for (final part in parts) {
        playback.add(part.graphic);
        times[part.graphic.id] = layer.start;
        if (parts.length > 1) {
          sources.add({
            'sourceId': id,
            'graphicId': part.graphic.id,
            'firstStroke': part.first,
          });
        }
      }
      for (final cue in cues) {
        final part = parts.lastWhere((p) => p.first <= cue.key.stroke);
        final key = (
          id: part.graphic.id,
          stroke: cue.key.stroke - part.first + 1,
        );
        links[key] = cue.value;
        if (key.stroke == 1) times[key.id] = cue.value.start;
      }
    }
    // Keep uncued details behind the object they originally followed.
    var prior = 0.0;
    for (final g in playback) {
      final time = times[g.id]!;
      if (time < prior && !links.containsKey((id: g.id, stroke: 1))) {
        times[g.id] = prior;
      }
      prior = times[g.id]!;
    }
    // A source finish must not obscure any of its separated pen layers.
    for (final g in playback) {
      final owner = g.sourceJson[traceOwnerKey];
      if (owner is String &&
          times.containsKey(owner) &&
          times[owner]! < times[g.id]!) {
        times[owner] = times[g.id]!;
      }
    }
    final originalPosition = {for (final (i, g) in playback.indexed) g.id: i};
    playback.sort((a, b) {
      final byTime = times[a.id]!.compareTo(times[b.id]!);
      return byTime != 0
          ? byTime
          : originalPosition[a.id]!.compareTo(originalPosition[b.id]!);
    });
    final moved = playback.indexed
        .where((e) => originalPosition[e.$2.id] != e.$1)
        .length;
    if (moved == 0 && sources.isEmpty) {
      return NarrationOrder(original, targets, const {'movedLayers': 0});
    }
    final paint = [
      for (final layer in original.paintOrder) ...pieces[layer.graphic.id]!,
    ];
    final ordered = withPaintOrder(playback, [
      for (final p in paint) p.graphic,
    ]);
    // Leave hidden elements in their slots and preserve their relative order.
    var index = 0;
    final scene = original.scene.copyWith(
      graphics: [
        for (final g in original.scene.graphics)
          g.visible ? ordered[index++] : g,
        ...ordered.skip(original.graphics.length),
      ],
    );
    if (!current()) throw const EditFailure('STALE_CONTEXT');
    final plan = await ScenePlan.build(
      scene,
      settings,
      store,
      previous: original,
      isCurrent: current,
    );
    if (!current()) throw const EditFailure('STALE_CONTEXT');
    return NarrationOrder(
      plan,
      WordTargets(
        {for (final k in links.keys) k: const []},
        SpokenTerms(const []),
        links,
      ),
      {'movedLayers': moved, 'parts': sources},
    );
  }
}
