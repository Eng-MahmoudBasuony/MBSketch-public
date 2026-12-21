part of 'renderer.dart';

extension _LayerPainter on DoodleRenderer {
  InkHandPose? _paintLayers(
    Canvas canvas,
    ProjectSettings settings,
    Iterable<GraphicPlan> graphics,
    double time, {
    ExplanationTrack? explanation,
    bool editing = false,
    bool completedArtwork = false,
    bool showHand = true,
    bool usePreviewCache = true,
  }) {
    canvas.save();
    final playing = !editing && !completedArtwork;
    late final clips = GuideClips();
    final transfer = !playing ? null : graphics.activeTransfer(time);
    final inkTime = transfer?.paintTime(time) ?? time;
    Offset? handPoint;
    var handScale = 1.0;
    for (final plan in graphics) {
      final g = plan.graphic, art = plan.artwork;
      final imageStyle = ImageElement.of(g);
      final early = !g.carried && time < plan.start;
      final schedule = plan.objectColor?.schedule;
      if (playing && early && schedule == null) continue;
      if (playing && paintBoardMotion(canvas, plan, graphics, time)) {
        continue;
      }
      final exit = !playing ? null : plan.exit;
      final exitProgress = exit?.easedProgress(time) ?? 0.0;
      if (exitProgress >= 1) continue;
      final exiting = exitProgress > 0;
      final p = !playing || g.preDrawn
          ? 1.0
          : guideProgress(plan, graphics, inkTime);
      if (early && p <= 0) continue;
      if (playing && p >= 1 && explanation?.paint(canvas, plan, time) == true) {
        continue;
      }
      final entrance = g.sourceJson[traceFinishKey] == true
          ? Entrance.fadeIn
          : imageStyle?.entranceStyle ?? settings.entrance;
      final alpha = guideOpacity(plan, graphics, inkTime, !playing);
      if (alpha <= 0) continue;
      if (alpha < 1) clips.save(canvas, plan, graphics, alpha);
      final (scale: s, size: paintedSize, offset: alignmentOffset) =
          placedArtwork(g, art.size);
      Offset worldTip(Offset tip) => placedTip(g, tip, alignmentOffset, s);
      _placeLayer(canvas, plan, alignmentOffset, exiting, exitProgress);
      final guided =
          entrance == Entrance.handDrawn &&
          (art.writing != null || plan.pacing != null) &&
          !art.isRaster;
      if (guided && (settings.retainPressureInk || p < 1)) {
        canvas.scale(s);
        final tip = _paintGuidedInk(canvas, plan, p, settings: settings);
        if (tip != null) {
          handPoint = worldTip(tip);
          handScale = plan.handScale(art.writing != null ? .55 : 1);
        }
      } else if (p >= 1 ||
          editing ||
          (g.sourceJson[traceFinishKey] != true &&
              (imageStyle != null
                  ? imageStyle.entranceStyle == null
                  : art.isRaster && !settings.revealRasterImages))) {
        canvas.scale(s);
        // Small canvas centerlines stay vector-sharp at rest as in export.
        art.paint(
          canvas,
          usePreviewCache: usePreviewCache && !plan.penAlignedReveal,
        );
      } else if (usesColorSweep(plan)) {
        canvas.scale(s);
        final tip = paintColorSweep(
          canvas,
          art,
          p,
          plan.voiceClock?.active ?? plan.duration,
          plan.objectColor,
        );
        if (!early || schedule!.moving(inkTime)) {
          handPoint = worldTip(tip);
          handScale = plan.handScale(schedule == null ? .55 : 1);
        }
      } else if (art.isRaster && entrance == Entrance.handDrawn) {
        // Preserve image texture. This is a reveal, never synthetic pen strokes.
        handPoint = null;
        canvas.scale(s);
        canvas.clipRect(
          Rect.fromLTWH(0, 0, art.size.width * p, art.size.height),
        );
        art.paint(canvas, usePreviewCache: usePreviewCache);
      } else if (art.contourReveal != null && entrance == Entrance.handDrawn) {
        final tip = _paintContour(canvas, art, s, p, usePreviewCache);
        handPoint = tip == null ? null : worldTip(tip);
        handScale = .55;
      } else if (art.revealPaint && entrance == Entrance.handDrawn) {
        // Reveal the original vector fills and texture.
        canvas.scale(s);
        canvas.clipRect(
          Rect.fromLTWH(0, 0, art.size.width * p, art.size.height),
        );
        art.paint(canvas, usePreviewCache: usePreviewCache);
        handPoint = worldTip(art.paintRevealPoint(p));
      } else if (entrance == Entrance.handDrawn) {
        handPoint = _paintStrokes(
          canvas,
          plan,
          settings,
          p,
          s,
          alignmentOffset,
          handPoint,
        );
      } else {
        _paintEntrance(
          canvas,
          art,
          g,
          entrance,
          paintedSize,
          p,
          s,
          usePreviewCache,
        );
      }
      canvas.restore();
      if (exiting) canvas.restore();
      if (alpha < 1) canvas.restore();
    }

    if (transfer?.at(time) case final travel?) {
      handPoint = travel.point;
      handScale = travel.scale;
    }
    final pose = handPoint == null
        ? null
        : InkHandPose.animated(handPoint, handScale, graphics.handAt(time));
    if (showHand && pose != null) paintHand(canvas, settings, pose);
    canvas.restore();
    return pose;
  }
}
