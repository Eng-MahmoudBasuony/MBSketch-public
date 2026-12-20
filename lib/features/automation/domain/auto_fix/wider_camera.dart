import 'dart:ui';

import '../../../../core/document/domain/project.dart';

/// Relax only the matching push/pull pair. Preserve the focus intervals,
/// easing, and identifiers, including the cut back to the wide scene.
Iterable<Scene> widenFocus(Scene scene, double time, Size size) sync* {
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
    for (final mix in [.5, .2, 0.0]) {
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
