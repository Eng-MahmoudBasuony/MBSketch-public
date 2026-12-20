part of 'video_review.dart';

extension _CompositionReview on _SceneReview {
  void composition() {
    final labels = <int, Rect>{};
    final board = Offset.zero & size;
    for (final (i, layer) in plan.graphics.indexed) {
      final g = layer.graphic;
      if (g.text == null || g.rotation != 0) continue;
      final box = g.rect;
      if (board.intersect(box) != box) {
        flag('composition', 'textOutsideBoard', layer.start, layer: i);
      }
      for (final entry in labels.entries) {
        final overlap = box.intersect(entry.value);
        if (overlap.isEmpty) continue;
        final smaller = math.min(
          box.width * box.height,
          entry.value.width * entry.value.height,
        );
        if (overlap.width * overlap.height > smaller * .10) {
          flag(
            'composition',
            'textOverlap',
            layer.start,
            layer: i,
            other: entry.key,
          );
        }
      }
      labels[i] = box;
    }
    // Inspect held camera positions, not text passing through a transition.
    for (final move in plan.scene.cameras.where(
      (m) => m.enabled && m.toZoom > 1,
    )) {
      final state = plan.cameraTimeline.resolve(size, move.end);
      for (final entry in labels.entries) {
        if (plan.graphics[entry.key].playbackEnd > move.end) continue;
        final box = entry.value;
        final screen = Rect.fromPoints(
          box.topLeft * state.scale + state.translate,
          box.bottomRight * state.scale + state.translate,
        );
        if (board.overlaps(screen) &&
            board.inflate(.5).intersect(screen) != screen) {
          flag('composition', 'croppedCaption', move.end, layer: entry.key);
        }
      }
    }
  }
}
