import 'dart:math' as math;
import 'dart:ui';

import '../document/domain/project.dart';

Offset rotatePoint(Offset point, Offset center, double angle) {
  if (angle == 0) return point;
  final delta = point - center;
  final cosine = math.cos(angle), sine = math.sin(angle);
  return center +
      Offset(
        delta.dx * cosine - delta.dy * sine,
        delta.dx * sine + delta.dy * cosine,
      );
}

Offset rotateVector(Offset vector, double angle) {
  if (angle == 0) return vector;
  final cosine = math.cos(angle), sine = math.sin(angle);
  return Offset(
    vector.dx * cosine - vector.dy * sine,
    vector.dx * sine + vector.dy * cosine,
  );
}

double normalizedAngle(double angle) {
  final wrapped = (angle + math.pi) % (2 * math.pi);
  return wrapped - math.pi;
}

Offset graphicPointToLocal(Graphic graphic, Offset point) =>
    rotatePoint(point, graphic.rect.center, -graphic.rotation);

bool graphicContains(Graphic graphic, Offset point, {double inflate = 0}) =>
    graphic.rect.inflate(inflate).contains(graphicPointToLocal(graphic, point));

Offset graphicRotationHandle(Graphic graphic, double distance) => rotatePoint(
  Offset(graphic.rect.center.dx, graphic.rect.top - distance),
  graphic.rect.center,
  graphic.rotation,
);

List<Offset> graphicCorners(Graphic graphic, {double inflate = 0}) {
  final rect = graphic.rect.inflate(inflate);
  return [rect.topLeft, rect.topRight, rect.bottomRight, rect.bottomLeft]
      .map((point) => rotatePoint(point, graphic.rect.center, graphic.rotation))
      .toList();
}

Rect graphicBounds(Graphic graphic, {Offset shift = Offset.zero}) {
  final corners = graphicCorners(graphic).map((point) => point + shift);
  var left = double.infinity,
      top = double.infinity,
      right = double.negativeInfinity,
      bottom = double.negativeInfinity;
  for (final point in corners) {
    left = math.min(left, point.dx);
    top = math.min(top, point.dy);
    right = math.max(right, point.dx);
    bottom = math.max(bottom, point.dy);
  }
  return Rect.fromLTRB(left, top, right, bottom);
}

/// Local axes shared by rendering, hit testing and resizing.
enum ResizeHandle {
  topLeft(-1, -1),
  top(0, -1),
  topRight(1, -1),
  right(1, 0),
  bottomRight(1, 1),
  bottom(0, 1),
  bottomLeft(-1, 1),
  left(-1, 0);

  const ResizeHandle(this.horizontal, this.vertical);
  final int horizontal, vertical;
  Offset point(Graphic graphic) => rotatePoint(
    graphic.rect.center +
        Offset(horizontal * graphic.width / 2, vertical * graphic.height / 2),
    graphic.rect.center,
    graphic.rotation,
  );
}

/// Pick the nearest visible handle rather than the first overlapping target.
/// Move-only mode deliberately bypasses all resize handles, including tiny ink.
ResizeHandle? hitResizeHandle(
  Graphic graphic,
  Offset point,
  double radius, {
  bool moveOnly = false,
}) {
  if (moveOnly || !radius.isFinite || radius < 0) return null;
  ResizeHandle? closest;
  var distance = radius;
  for (final handle in ResizeHandle.values) {
    final candidate = (handle.point(graphic) - point).distance;
    if (candidate <= distance) {
      closest = handle;
      distance = candidate;
    }
  }
  return closest;
}

Graphic resizeGraphicFromHandle(
  Graphic graphic,
  ResizeHandle handle,
  Offset localDelta, {
  bool preserveAspect = false,
}) {
  if (graphic.locked || !localDelta.dx.isFinite || !localDelta.dy.isFinite) {
    return graphic;
  }
  var width = (graphic.width + localDelta.dx * handle.horizontal)
      .clamp(5, 20000)
      .toDouble();
  var height = (graphic.height + localDelta.dy * handle.vertical)
      .clamp(5, 20000)
      .toDouble();
  if (preserveAspect) {
    final dx = handle.horizontal == 0
        ? 0.0
        : localDelta.dx * handle.horizontal / graphic.width;
    final dy = handle.vertical == 0
        ? 0.0
        : localDelta.dy * handle.vertical / graphic.height;
    final scale = (1 + (dx.abs() >= dy.abs() ? dx : dy)).clamp(.01, 100.0);
    width = graphic.width * scale;
    height = graphic.height * scale;
  }
  final centerShift = rotateVector(
    Offset(
      handle.horizontal * (width - graphic.width) / 2,
      handle.vertical * (height - graphic.height) / 2,
    ),
    graphic.rotation,
  );
  final center = graphic.rect.center + centerShift;
  return graphic.copyWith(
    x: center.dx - width / 2,
    y: center.dy - height / 2,
    width: width,
    height: height,
  );
}
