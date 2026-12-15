import 'dart:ui';

import '../../../../core/document/domain/image_element.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/graphic_transform.dart';

/// Geometry only. The caller decides when a gesture commits to history.
class SelectionTransforms {
  const SelectionTransforms(this.scene, this.selection);
  final Scene scene;
  final Set<String> selection;

  bool _editable(Graphic g) => !g.locked && selection.contains(g.id);

  Scene _map(Graphic Function(Graphic) transform) => scene.copyWith(
    graphics: [for (final g in scene.graphics) _editable(g) ? transform(g) : g],
  );

  Scene move(Offset delta) =>
      _map((g) => g.copyWith(x: g.x + delta.dx, y: g.y + delta.dy));
  Scene rotate(double delta) =>
      _map((g) => g.copyWith(rotation: normalizedAngle(g.rotation + delta)));

  Scene resizeFromHandle(
    ResizeHandle handle,
    Offset delta, {
    required bool preserveAspect,
  }) => _map(
    (g) => resizeGraphicFromHandle(
      g,
      handle,
      delta,
      preserveAspect: preserveAspect || ImageElement.of(g) != null,
    ),
  );

  Scene resize(Offset delta) {
    final selected = scene.graphics.where(_editable).toList();
    if (selected.length <= 1 ||
        !selected.any((g) => ImageElement.of(g) != null)) {
      return _map((g) => _resizedGraphic(g, delta));
    }
    final bounds = _bounds(selected);
    final scale = _aspectScale(delta, bounds.size);
    return _map(
      (g) => g.copyWith(
        x: bounds.left + (g.x - bounds.left) * scale,
        y: bounds.top + (g.y - bounds.top) * scale,
        width: g.width * scale,
        height: g.height * scale,
      ),
    );
  }

  Rect _bounds(List<Graphic> selected) =>
      selected.map((g) => g.rect).reduce((a, b) => a.expandToInclude(b));
  double _aspectScale(Offset delta, Size size) {
    final dx = delta.dx / size.width, dy = delta.dy / size.height;
    return (1 + (dx.abs() >= dy.abs() ? dx : dy)).clamp(.01, 100.0);
  }

  Graphic _resizedGraphic(Graphic graphic, Offset delta) {
    var width = (graphic.width + delta.dx).clamp(5, 20000).toDouble();
    var height = (graphic.height + delta.dy).clamp(5, 20000).toDouble();
    if (ImageElement.of(graphic) != null) {
      final scale = _aspectScale(delta, Size(graphic.width, graphic.height));
      width = graphic.width * scale;
      height = graphic.height * scale;
    }
    if (graphic.rotation == 0) {
      return graphic.copyWith(width: width, height: height);
    }
    final fixedTopLeft = rotatePoint(
      graphic.rect.topLeft,
      graphic.rect.center,
      graphic.rotation,
    );
    final half = Offset(width / 2, height / 2);
    final topLeftOffset = half + rotateVector(-half, graphic.rotation);
    final topLeft = fixedTopLeft - topLeftOffset;
    return graphic.copyWith(
      x: topLeft.dx,
      y: topLeft.dy,
      width: width,
      height: height,
    );
  }

  Scene? align(String alignment, Size canvas) {
    final selected = scene.graphics.where(_editable).toList();
    if (selected.isEmpty) return null;
    final bounds = selected.length == 1
        ? Offset.zero & canvas
        : _bounds(selected);
    return _map(
      (g) => switch (alignment) {
        'left' => g.copyWith(x: bounds.left),
        'right' => g.copyWith(x: bounds.right - g.width),
        'top' => g.copyWith(y: bounds.top),
        'bottom' => g.copyWith(y: bounds.bottom - g.height),
        'center' => g.copyWith(x: bounds.center.dx - g.width / 2),
        _ => g.copyWith(y: bounds.center.dy - g.height / 2),
      },
    );
  }
}
