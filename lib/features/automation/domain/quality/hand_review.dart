part of 'video_review.dart';

extension _HandReview on _SceneReview {
  Future<void> hand(int frames, double offset, bool Function() current) async {
    var work = 0;
    for (final (i, layer) in plan.graphics.indexed) {
      if (layer.graphic.preDrawn || layer.duration <= 0) continue;
      final first = math.max(0, ((layer.start - offset) * fps).ceil());
      final end = math.min(
        frames - 1,
        ((layer.start + layer.duration - offset) * fps).ceil(),
      );
      final stride = math.max(1, ((end - first) / 600).ceil());
      Offset? previous;
      var jump = false, offscreen = false, tracked = false;
      for (var frame = first; frame < end; frame += stride) {
        if (++work % 256 == 0) {
          await Future<void>.delayed(Duration.zero);
          if (!current()) throw const EditFailure('STALE_CONTEXT');
        }
        final t = frame / fps + offset;
        final tip = plannedTip(layer, plan.graphics, t);
        if (tip == null) break;
        tracked = true;
        results.samples++;
        final view = plan.cameraTimeline.resolve(size, t);
        final screen = tip * view.scale + view.translate;
        if (!offscreen && !(Offset.zero & size).inflate(1).contains(screen)) {
          flag('hand', 'tipOutsideFrame', t, layer: i);
          offscreen = true;
        }
        // Bound apparent speed in screen widths per second. A long pen-up
        // move is still visible, so include it but report only its first spike.
        if (!jump &&
            previous != null &&
            (screen - previous).distance * fps > size.width * stride * 8) {
          flag('hand', 'rapidTipTravel', t, layer: i);
          jump = true;
        }
        previous = screen;
      }
      if (tracked) {
        results.tracked++;
      } else {
        results.untracked++;
      }
    }
  }
}
