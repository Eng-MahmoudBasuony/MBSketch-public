part of 'timeline.dart';

List<GraphicPlan>? _resolvePaintOrder(
  List<GraphicPlan> graphics,
  List<Graphic> visible,
  ScenePlan? previous,
  bool Function()? isCurrent,
) {
  List<GraphicPlan>? ordered;
  // Timing edits do not alter containment/compositing. Rebind an already
  // resolved order to the new plans without probing the vector masks again.
  if (previous?._paintOrder != null &&
      previous!.graphics.length == graphics.length) {
    final old = previous.graphics;
    bool samePlacement(int i) {
      final a = old[i], b = graphics[i];
      final x = a.graphic, y = b.graphic;
      return x.id == y.id &&
          identical(a.artwork, b.artwork) &&
          x.x == y.x &&
          x.y == y.y &&
          x.width == y.width &&
          x.height == y.height &&
          x.rotation == y.rotation &&
          identical(x.sourceJson, y.sourceJson);
    }

    var unchanged = true;
    for (var i = 0; i < graphics.length && unchanged; i++) {
      unchanged = samePlacement(i);
    }
    if (unchanged) {
      final replacements = {
        for (var i = 0; i < old.length; i++) old[i]: graphics[i],
      };
      ordered = List.unmodifiable(
        previous.paintOrder.map((g) => replacements[g]!),
      );
    }
  }
  // Exit previews must be ready to paint before their playback clock starts.
  // Keep legacy scenes lazy, while resolving reference compositing during the
  // prepared exit plan rather than inside its first rendered frame.
  if (ordered == null && graphics.any((g) => g.exit != null)) {
    ordered = List.unmodifiable(
      referencePaintOrder(
        visible,
        graphics.map((g) => g.artwork).toList(),
      ).map((i) => graphics[i]),
    );
    _checkBuild(isCurrent);
  }
  return ordered;
}
