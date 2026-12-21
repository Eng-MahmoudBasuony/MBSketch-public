import 'dart:math' as math;
import 'dart:ui';

import '../../../../core/document/domain/project.dart';

/// Relax only the matching push/pull pair. Preserve the focus intervals,
/// easing, and identifiers, including the cut back to the wide scene.
Iterable<Scene> widenFocus(
  Scene scene,
  double time,
  Size size, {
  Iterable<Rect> captions = const [],
}) sync* {
  final center = size.center(Offset.zero);
  for (var i = 0; i + 1 < scene.cameras.length; i++) {
    final a = scene.cameras[i], b = scene.cameras[i + 1];
    if (!a.enabled ||
        !b.enabled ||
        a.fromZoom != 1 ||
        b.toZoom != 1 ||
        a.toZoom <= 1 ||
        a.toZoom != b.fromZoom ||
        a.toX != b.fromX ||
        a.toY != b.fromY ||
        a.end > b.start ||
        time < a.start ||
        time > b.end ||
        Offset(a.fromX, a.fromY) != center ||
        Offset(b.toX, b.toY) != center) {
      continue;
    }
    // A centered zoom can retain motion while keeping a small reading gutter.
    var limit = 1.0;
    if (Offset(a.toX, a.toY) == center) {
      final margin = size.shortestSide * .04;
      for (final box in captions) {
        final delta = box.center - center;
        final width = delta.dx.abs() + box.width / 2;
        final height = delta.dy.abs() + box.height / 2;
        if (width <= 0 || height <= 0) continue;
        final zoom = math.min(
          (center.dx - margin) / width,
          (center.dy - margin) / height,
        );
        limit = math.min(limit, ((zoom - 1) / (a.toZoom - 1)).clamp(0.0, 1.0));
      }
    }
    for (final mix in {math.min(.5, limit), math.min(.2, limit), 0.0}) {
      final aim = Offset.lerp(center, Offset(a.toX, a.toY), mix)!;
      final zoom = 1 + (a.toZoom - 1) * mix;
      final next = [...scene.cameras];
      CameraMove adjust(CameraMove move, bool push) => CameraMove(
        id: move.id,
        sourceJson: move.sourceJson,
        start: move.start,
        end: move.end,
        ease: move.ease,
        fromZoom: push ? 1 : zoom,
        toZoom: push ? zoom : 1,
        fromX: push ? center.dx : aim.dx,
        fromY: push ? center.dy : aim.dy,
        toX: push ? aim.dx : center.dx,
        toY: push ? aim.dy : center.dy,
      );
      next[i] = adjust(a, true);
      next[i + 1] = adjust(b, false);
      yield scene.copyWith(cameras: next);
    }
    return;
  }
}
