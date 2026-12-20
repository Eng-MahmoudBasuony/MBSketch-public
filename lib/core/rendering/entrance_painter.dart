part of 'renderer.dart';

Offset? _paintContour(
  Canvas canvas,
  Artwork art,
  double s,
  double p,
  bool usePreviewCache,
) {
  final reveal = art.contourReveal!;
  canvas.scale(s);
  canvas.saveLayer(Offset.zero & art.size, Paint());
  art.paint(canvas, usePreviewCache: usePreviewCache);
  canvas.saveLayer(
    Offset.zero & art.size,
    Paint()..blendMode = BlendMode.dstIn,
  );
  final inkProgress = (p / DoodleRenderer.contourInkPhaseEnd).clamp(0.0, 1.0);
  final tip = reveal.paintMask(
    canvas,
    inkProgress,
    fillProgress: reveal.hasInk
        ? ((p - DoodleRenderer.contourInkPhaseEnd) /
                  DoodleRenderer.contourFillPhaseLength)
              .clamp(0.0, 1.0)
        : p,
  );
  canvas.restore();
  canvas.restore();
  return p >= DoodleRenderer.contourInkPhaseEnd || !reveal.hasInk ? null : tip;
}

void _paintEntrance(
  Canvas canvas,
  Artwork art,
  Graphic g,
  Entrance entrance,
  Size paintedSize,
  double p,
  double s,
  bool usePreviewCache,
) {
  if (entrance == Entrance.popIn) {
    final e = popEase(p);
    canvas.translate(paintedSize.width / 2, paintedSize.height / 2);
    canvas.scale(e);
    canvas.translate(-paintedSize.width / 2, -paintedSize.height / 2);
  }
  if (entrance == Entrance.fadeIn) {
    canvas.saveLayer(
      Rect.fromLTWH(0, 0, g.width, g.height),
      Paint()..color = Colors.white.withValues(alpha: p),
    );
  }
  canvas.scale(s);
  art.paint(canvas, usePreviewCache: usePreviewCache);
  if (entrance == Entrance.fadeIn) canvas.restore();
}

void _paintTransition(
  Canvas canvas,
  ProjectSettings settings,
  Rect rect,
  double opacity,
) {
  if (settings.isTransparent) {
    canvas.drawRect(
      rect,
      Paint()
        ..blendMode = BlendMode.dstOut
        ..color = Colors.white.withValues(alpha: opacity),
    );
  } else if (settings.boardBackground == BoardBackground.board) {
    // Preserve legacy board transitions byte-for-byte.
    canvas.drawRect(
      rect,
      Paint()..color = Colors.white.withValues(alpha: opacity),
    );
  } else {
    canvas.saveLayer(
      rect,
      Paint()..color = Colors.white.withValues(alpha: opacity),
    );
    canvas.clipRect(rect);
    BoardBackgroundPainter.paint(canvas, settings.size, settings);
    canvas.restore();
  }
}

void _placeLayer(
  Canvas canvas,
  GraphicPlan plan,
  Offset alignmentOffset,
  bool exiting,
  double exitProgress,
) {
  final g = plan.graphic, exit = plan.exit;
  if (exiting) {
    canvas.saveLayer(
      null,
      Paint()
        ..color = Color.fromRGBO(
          255,
          255,
          255,
          exit!.strategy.opacity(exitProgress),
        ),
    );
    exit.strategy.transform(
      canvas,
      g.rect,
      exitProgress,
      exit.settings.direction,
    );
  }
  canvas.save();
  if (g.rotation != 0) {
    canvas.translate(g.rect.center.dx, g.rect.center.dy);
    canvas.rotate(g.rotation);
    canvas.translate(-g.rect.center.dx, -g.rect.center.dy);
  }
  canvas.translate(g.x, g.y);
  canvas.translate(alignmentOffset.dx, alignmentOffset.dy);
}
