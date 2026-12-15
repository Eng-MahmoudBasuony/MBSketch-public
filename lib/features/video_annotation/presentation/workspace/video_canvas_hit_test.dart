import 'dart:ui';

import '../../../../core/rendering/graphic_transform.dart';
import '../../domain/video_ink_plan.dart';

/// Pure hit policy for editor gestures. Source geometry, clipping, rotation and
/// exact tracking PTS share the prepared renderer inputs; document order is the
/// sole compositing order. Exit animations are edited at a stable prior frame.
class VideoCanvasHitTest {
  static PreparedVideoInk? pick(
    VideoInkPlan prepared,
    Offset point, {
    required Duration displayedFrame,
    required Duration clock,
  }) {
    if (!point.dx.isFinite || !point.dy.isFinite) return null;
    final seconds = clock.inMicroseconds / Duration.microsecondsPerSecond;
    for (final item in prepared.ink.reversed) {
      final annotation = item.annotation, graphic = annotation.graphic;
      if (!graphic.visible ||
          graphic.locked ||
          !annotation.timing.visibleAt(clock) ||
          (item.plan.exit != null && seconds >= item.plan.exit!.start)) {
        continue;
      }
      final viewport = item.target?.viewport;
      if (viewport != null &&
          !Rect.fromLTWH(
            viewport.x.toDouble(),
            viewport.y.toDouble(),
            viewport.width.toDouble(),
            viewport.height.toDouble(),
          ).contains(point)) {
        continue;
      }
      final transform = item.transformAtFrame(
        displayedFrame,
        prepared.document.source.fingerprint,
      );
      if (transform == null) continue;
      final inverse = transform.inverse;
      final mapped = inverse.map(point.dx, point.dy);
      if (!graphicContains(graphic, Offset(mapped.x, mapped.y))) continue;
      return item;
    }
    return null;
  }
}
