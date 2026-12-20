part of 'renderer.dart';

({double start, double end})? _drawingInterval(
  ProjectSettings settings,
  GraphicPlan plan,
) {
  final artwork = plan.artwork;
  final image = ImageElement.of(plan.graphic);
  final entrance = image?.entranceStyle ?? settings.entrance;
  if (plan.graphic.preDrawn) return null;
  if (!plan.graphic.visible || plan.duration <= 0) return null;
  if (usesColorSweep(plan)) {
    return (start: plan.start, end: plan.start + plan.duration);
  }
  if (plan.graphic.sourceJson[traceFinishKey] == true ||
      entrance != Entrance.handDrawn ||
      artwork.isRaster ||
      (artwork.contourReveal != null && !artwork.contourReveal!.hasInk) ||
      (!artwork.revealPaint && artwork.metrics.isEmpty)) {
    return null;
  }
  return (
    start: plan.start,
    end:
        plan.start +
        plan.duration *
            (artwork.contourReveal == null
                ? 1
                : DoodleRenderer.contourInkPhaseEnd),
  );
}
