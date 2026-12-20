import 'dart:math' as math;
import 'dart:ui';

import '../document/domain/board_action.dart';
import '../document/domain/project.dart';
import 'artwork.dart';
import 'graphic_transform.dart';
import 'ink_mask.dart';
import 'renderer.dart';
import 'timeline.dart';
import 'trace_finish.dart';

const pixelGripKey = 'MBSketchPixelGripV1';
final _masks = Expando<List<Rect>>();

Future<void> prepareGripMasks(
  List<GraphicPlan> layers,
  ProjectSettings settings,
  ArtworkStore store,
  bool Function()? isCurrent,
) async {
  final renderer = DoodleRenderer(store);
  var remaining = 24000;
  for (final layer in layers.take(128)) {
    if (remaining <= 0) break;
    if (store.isDisposed || isCurrent?.call() == false) {
      throw const PlanBuildCancelled();
    }
    final g = layer.graphic;
    if (g.route != null || layer.exit != null) continue;
    final bounds = graphicBounds(g).inflate(2);
    final runs = await rasterInk(bounds, (canvas) {
      renderer.paintInk(
        canvas,
        settings,
        [layer],
        layer.start + layer.duration,
        completedArtwork: true,
        showHand: false,
        usePreviewCache: false,
      );
    }, math.min(remaining, 4096));
    if (runs != null) {
      _masks[layer] = runs;
      remaining -= runs.length;
    }
  }
  if (isCurrent?.call() == false) throw const PlanBuildCancelled();
}

List<Rect> visibleObstacles(
  Iterable<GraphicPlan> layers,
  double time, [
  Rect? viewport,
]) {
  final boxes = <Rect>[];
  for (final layer in layers) {
    final g = layer.graphic;
    if (!g.visible ||
        (!g.staticCarry && time < layer.start + layer.duration) ||
        (layer.exit != null && time >= layer.playbackEnd)) {
      continue;
    }
    final mask = _masks[layer];
    if (mask != null && guideOpacity(layer, layers, time, false) <= 0) continue;
    if (mask == null) {
      final box = viewport == null ? g.rect : g.rect.intersect(viewport);
      if (!box.isEmpty) boxes.add(box);
      continue;
    }
    for (final area in mask) {
      final r = viewport == null ? area : area.intersect(viewport);
      if (!r.isEmpty) boxes.add(r);
    }
  }
  return boxes;
}
