part of 'renderer.dart';

Offset? _paintGuidedInk(
  Canvas canvas,
  GraphicPlan plan,
  double progress, {
  required ProjectSettings settings,
}) {
  final retain = settings.retainPressureInk;
  final graphic = plan.graphic;
  final writing = plan.artwork.writing;
  final motion = plan.motion!;
  final color = writing == null
      ? plan.centerlineInk!.color
      : Color(graphic.color);
  if (retain) {
    return plan.artwork.retainedInk.paint(
      canvas,
      motion,
      progress,
      color,
      graphic.rotation,
      settings.penInk,
    );
  }
  final pressure = graphic.sourceJson[pressureInkKey] == true;
  return motion.paintAt(
    canvas,
    progress,
    color,
    pressureRotation: pressure ? graphic.rotation : null,
  );
}

Offset? _paintStrokes(
  Canvas canvas,
  GraphicPlan plan,
  ProjectSettings settings,
  double p,
  double s,
  Offset alignmentOffset,
  Offset? handPoint,
) {
  final art = plan.artwork, g = plan.graphic;
  double cursor = 0;
  final total = art.strokeLength;
  for (var step = 0; step < art.metrics.length; step++) {
    final id =
        plan.penAlignedReveal && art.penStrokes.length == art.metrics.length
        ? art.penStrokes[step].id
        : step + 1;
    final index = id.abs() - 1;
    final metric = art.metrics[index];
    final timingLength = art.strokeLengths[index];
    final localDuration = total > 0 ? timingLength / total : 0;
    final f = localDuration > 0
        ? ((p - cursor) / localDuration).clamp(0.0, 1.0)
        : 1.0;
    if (f > 0) {
      canvas.save();
      canvas.scale(s);
      if (index < art.strokeClips.length && art.strokeClips[index] != null) {
        canvas.clipPath(art.strokeClips[index]!);
      }
      canvas.drawPath(
        plan.penAlignedReveal
            ? revealCenterline(metric, f, reverse: id < 0)
            : revealStroke(metric, timingLength, settings.strokeWidth, f),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = plan.centerlineInk?.width ?? settings.strokeWidth / s
          ..color = index < art.strokeColors.length
              ? Color(art.strokeColors[index])
              : plan.centerlineInk?.color ?? Color(settings.strokeColor)
          ..strokeCap = plan.centerlineInk != null
              ? StrokeCap.round
              : StrokeCap.butt
          ..strokeJoin = plan.centerlineInk != null
              ? StrokeJoin.round
              : StrokeJoin.miter
          ..strokeMiterLimit = 10,
      );
      canvas.restore();
    }
    if (p >= cursor) {
      final tangent = metric.getTangentForOffset(
        metric.length * (id < 0 ? 1 - f : f),
      );
      if (tangent != null) {
        handPoint = rotatePoint(
          Offset(g.x, g.y) + alignmentOffset + tangent.position * s,
          g.rect.center,
          g.rotation,
        );
      }
    }
    cursor += localDuration;
  }
  return handPoint;
}
