import 'dart:math' as math;
import 'dart:ui';

import '../../focus/domain/focus_targets.dart';

enum CameraFrameCorner { topLeft, topRight, bottomLeft, bottomRight }

/// Pure framing math. A corner resize keeps the opposite corner and video ratio.
class CameraFrameGeometry {
  CameraFrameGeometry._();
  static const minimumEdge = .001;
  // One exponential zoom step per 400 scroll pixels, independent of viewport.
  static const scrollSensitivity = 400.0;
  // Bound a coalesced wheel event without limiting saved camera zoom values.
  static const maximumScrollStep = 160.0;

  static Rect resize(
    Rect initial,
    CameraFrameCorner corner,
    Offset delta,
    Size canvas,
  ) {
    final left =
        corner == CameraFrameCorner.topLeft ||
        corner == CameraFrameCorner.bottomLeft;
    final top =
        corner == CameraFrameCorner.topLeft ||
        corner == CameraFrameCorner.topRight;
    final sx = left ? -1.0 : 1.0, sy = top ? -1.0 : 1.0;
    final anchor = Offset(
      left ? initial.right : initial.left,
      top ? initial.bottom : initial.top,
    );
    final dragged =
        Offset(
          left ? initial.left : initial.right,
          top ? initial.top : initial.bottom,
        ) +
        delta;
    final vector = dragged - anchor;
    final ratio = canvas.aspectRatio;
    final height =
        ((sx * vector.dx * ratio + sy * vector.dy) / (ratio * ratio + 1)).clamp(
          minimumEdge,
          canvas.height / FocusLimits.minZoom,
        );
    final opposite = anchor + Offset(sx * height * ratio, sy * height);
    return Rect.fromPoints(anchor, opposite);
  }

  static double scrollZoom(double zoom, double scrollDelta) => math.max(
    FocusLimits.minZoom,
    zoom *
        math.exp(
          -scrollDelta.clamp(-maximumScrollStep, maximumScrollStep) /
              scrollSensitivity,
        ),
  );
}
