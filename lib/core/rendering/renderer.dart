import '../document/domain/drawing_hands.dart';
import 'stroke_reveal.dart';
import 'board_background_painter.dart';

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show ValueListenable;

import '../document/domain/project.dart';
import '../document/domain/image_element.dart';
import 'artwork.dart';
import 'artwork_placement.dart';
import 'graphic_transform.dart';
import 'timeline.dart';
import 'export_timeline.dart';

part 'ink_hand_painter.dart';
part 'scene_painter.dart';

class DoodleRenderer {
  const DoodleRenderer(this.store);
  final ArtworkStore store;
  // Contour traces spend their final phase filling settled artwork; the pen
  // has completed its ink by this point. Shared with prepared audio activity.
  static const contourInkPhaseEnd = .8;
  // Preserve the existing decimal denominator rather than recomputing 1 - .8,
  // which introduces a different floating-point value in intermediate frames.
  static const contourFillPhaseLength = .2;

  /// Drawing activity follows the same entrance/artwork branches as paintInk.
  /// Raster wipes, direct appearances and fill-only contours have no pen path.
  static ({double start, double end})? drawingInterval(
    ProjectSettings settings,
    GraphicPlan plan,
  ) {
    final artwork = plan.artwork;
    final image = ImageElement.of(plan.graphic);
    final entrance = image?.entranceStyle ?? settings.entrance;
    if (!plan.graphic.visible ||
        plan.duration <= 0 ||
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
              (artwork.contourReveal == null ? 1 : contourInkPhaseEnd),
    );
  }

  void paintProject(
    Canvas canvas,
    Size output,
    ProjectPlan plan,
    double time, {
    bool hideHand = false,
    ExportSample? exportSample,
    bool usePreviewCache = true,
  }) {
    final size = plan.project.settings.size;
    if (plan.project.settings.isTransparent) {
      canvas.saveLayer(Offset.zero & output, Paint());
    } else {
      canvas.save();
    }
    canvas.scale(output.width / size.width, output.height / size.height);
    canvas.clipRect(Offset.zero & size);
    if (exportSample?.sceneIndex case final sceneIndex?) {
      final scene = plan.segments[sceneIndex].plan;
      final localTime = exportSample!.sceneTime!;
      paintScene(
        canvas,
        plan.project.settings,
        scene,
        localTime,
        showHand: !exportSample.hideHand,
        usePreviewCache: usePreviewCache,
      );
      if (exportSample.transitionSegmentIndex case final transitionIndex?) {
        // WPF leaves the outgoing canvas and its camera transform untouched
        // while adding the white transition rectangle to that same canvas.
        final camera = scene.cameraTimeline.resolve(size, localTime);
        canvas.save();
        canvas.translate(camera.translate.dx, camera.translate.dy);
        canvas.scale(camera.scale);
        final transition = plan.segments[transitionIndex].transition;
        final progress = exportSample.transitionProgress!;
        _paintTransition(
          canvas,
          plan.project.settings,
          Rect.fromLTWH(
            0,
            0,
            size.width * (transition == Transition.wipe ? progress : 1),
            size.height,
          ),
          transition == Transition.crossfade ? progress : 1,
        );
        canvas.restore();
      }
      canvas.restore();
      return;
    }
    final i = plan.indexAt(time);
    final segment = plan.segments[i];
    if (time < segment.contentStart && i > 0) {
      final previous = plan.segments[i - 1];
      paintScene(
        canvas,
        plan.project.settings,
        previous.plan,
        previous.plan.duration,
        showHand: false,
        usePreviewCache: usePreviewCache,
      );
      final p = ((time - segment.start) / segment.transitionDuration).clamp(
        0.0,
        1.0,
      );
      // The original keeps the outgoing canvas transform for the overlay.
      final camera = previous.plan.cameraTimeline.resolve(
        size,
        previous.plan.duration,
      );
      canvas.save();
      canvas.translate(camera.translate.dx, camera.translate.dy);
      canvas.scale(camera.scale);
      // Reference transitions cover the outgoing image before the next scene.
      _paintTransition(
        canvas,
        plan.project.settings,
        Rect.fromLTWH(
          0,
          0,
          size.width * (segment.transition == Transition.wipe ? p : 1),
          size.height,
        ),
        segment.transition == Transition.crossfade ? p : 1,
      );
      canvas.restore();
    } else {
      paintScene(
        canvas,
        plan.project.settings,
        segment.plan,
        scenePreviewTime(
          segment,
          time - segment.contentStart,
          plan.project.settings.videoRate.fps,
          frameCount: plan.exportClock.scenes[i].contentFrames,
          localOffset: plan.exportClock.scenes[i].localOffset(
            plan.project.settings.videoRate.fps,
          ),
        ),
        showHand: !hideHand,
        usePreviewCache: usePreviewCache,
      );
    }
    canvas.restore();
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

  /// [completedArtwork] is for editor framing auditions: camera time still
  /// advances, while artwork is fully revealed. Playback/export keep it false.
  void paintScene(
    Canvas canvas,
    ProjectSettings settings,
    ScenePlan scene,
    double time, {
    bool editing = false,
    bool completedArtwork = false,
    bool showHand = true,
    bool usePreviewCache = true,
  }) {
    final size = settings.size;
    BoardBackgroundPainter.paint(canvas, size, settings);
    canvas.save();
    if (!editing) {
      final camera = scene.cameraTimeline.resolve(size, time);
      canvas.translate(camera.translate.dx, camera.translate.dy);
      canvas.scale(camera.scale);
    }
    paintInk(
      canvas,
      settings,
      scene.paintOrder,
      time,
      editing: editing,
      completedArtwork: completedArtwork,
      showHand: showHand,
      usePreviewCache: usePreviewCache,
    );
    canvas.restore();
  }

  /// Shared ink, exits and hand only. The caller owns the background, viewport
  /// and camera/target transform. Plans must be prepared before rendering.
  InkHandPose? paintInk(
    Canvas canvas,
    ProjectSettings settings,
    Iterable<GraphicPlan> graphics,
    double time, {
    bool editing = false,
    bool completedArtwork = false,
    bool showHand = true,
    bool usePreviewCache = true,
  }) {
    canvas.save();
    Offset? handPoint;
    var referenceHandScale = 1.0;
    for (final plan in graphics) {
      final g = plan.graphic, art = plan.artwork;
      final imageStyle = ImageElement.of(g);
      if (!editing && !completedArtwork && time < plan.start) continue;
      final exit = editing || completedArtwork ? null : plan.exit;
      final exitProgress = exit?.easedProgress(time) ?? 0.0;
      if (exitProgress >= 1) continue;
      final exiting = exitProgress > 0;
      final p = editing || completedArtwork ? 1.0 : plan.progress(time);
      final entrance = imageStyle?.entranceStyle ?? settings.entrance;
      final placement = ArtworkPlacement.fit(art.size, Size(g.width, g.height));
      final centered = g.sourceJson['FlutterContentAlignment'] == 'center';
      final s = centered && g.text != null
          ? placement.scale.clamp(0.0, 1.0)
          : placement.scale;
      final paintedSize = art.size * s;
      final alignmentOffset = centered
          ? Offset(
              (g.width - paintedSize.width) / 2,
              (g.height - paintedSize.height) / 2,
            )
          : Offset.zero;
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
      if (p >= 1 ||
          editing ||
          (imageStyle != null
              ? imageStyle.entranceStyle == null
              : art.isRaster && !settings.revealRasterImages)) {
        canvas.scale(s);
        // Small canvas centerlines stay vector-sharp at rest as in export.
        art.paint(
          canvas,
          usePreviewCache: usePreviewCache && !plan.penAlignedReveal,
        );
      } else if (art.isRaster && entrance == Entrance.handDrawn) {
        // Preserve image texture. This is a reveal, never synthetic pen strokes.
        handPoint = null;
        canvas.scale(s);
        canvas.clipRect(
          Rect.fromLTWH(0, 0, art.size.width * p, art.size.height),
        );
        art.paint(canvas, usePreviewCache: usePreviewCache);
      } else if (art.writing != null && entrance == Entrance.handDrawn) {
        canvas.scale(s);
        final tip = art.writing!.at(p, canvas, Color(g.color));
        handPoint = rotatePoint(
          Offset(g.x, g.y) + alignmentOffset + tip * s,
          g.rect.center,
          g.rotation,
        );
        referenceHandScale = .55;
      } else if (art.contourReveal != null && entrance == Entrance.handDrawn) {
        final reveal = art.contourReveal!;
        canvas.scale(s);
        canvas.saveLayer(Offset.zero & art.size, Paint());
        art.paint(canvas, usePreviewCache: usePreviewCache);
        canvas.saveLayer(
          Offset.zero & art.size,
          Paint()..blendMode = BlendMode.dstIn,
        );
        final inkProgress = (p / contourInkPhaseEnd).clamp(0.0, 1.0);
        final tip = reveal.paintMask(
          canvas,
          inkProgress,
          fillProgress: reveal.hasInk
              ? ((p - contourInkPhaseEnd) / contourFillPhaseLength).clamp(
                  0.0,
                  1.0,
                )
              : p,
        );
        canvas.restore();
        canvas.restore();
        handPoint = p >= contourInkPhaseEnd || !reveal.hasInk
            ? null
            : rotatePoint(
                Offset(g.x, g.y) + alignmentOffset + tip * s,
                g.rect.center,
                g.rotation,
              );
        // Keep the user's selected hand/pen while limiting obstruction of small
        // reference details. Legacy artwork retains its original hand size.
        referenceHandScale = .55;
      } else if (art.revealPaint && entrance == Entrance.handDrawn) {
        // New reference traces reveal their actual filled vector artwork,
        // including texture, instead of thin surrogate outlines followed by a
        // last-frame colour swap. Ordinary and legacy SVG retain their strokes.
        canvas.scale(s);
        canvas.clipRect(
          Rect.fromLTWH(0, 0, art.size.width * p, art.size.height),
        );
        art.paint(canvas, usePreviewCache: usePreviewCache);
        handPoint = rotatePoint(
          Offset(g.x, g.y) + alignmentOffset + art.paintRevealPoint(p) * s,
          g.rect.center,
          g.rotation,
        );
      } else if (entrance == Entrance.handDrawn) {
        double cursor = 0;
        final total = art.strokeLength;
        for (var step = 0; step < art.metrics.length; step++) {
          final id =
              plan.penAlignedReveal &&
                  art.penStrokes.length == art.metrics.length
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
            if (index < art.strokeClips.length &&
                art.strokeClips[index] != null) {
              canvas.clipPath(art.strokeClips[index]!);
            }
            canvas.drawPath(
              plan.penAlignedReveal
                  ? revealCenterline(metric, f, reverse: id < 0)
                  : revealStroke(metric, timingLength, settings.strokeWidth, f),
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth =
                    plan.centerlineInk?.width ?? settings.strokeWidth / s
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
      } else {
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
      canvas.restore();
      if (exiting) canvas.restore();
      // Completed children may paint after their active containing panel.
      // They must not clear the active drawing hand.
    }
    final pose = handPoint == null
        ? null
        : InkHandPose(handPoint, referenceHandScale);
    if (showHand && pose != null) paintHand(canvas, settings, pose);
    canvas.restore();
    return pose;
  }

  /// Paint the prepared ink endpoint after all annotation layers. The caller
  /// applies its target transform to both ink and hand; geometry is shared with
  /// scene playback rather than reconstructed by video presentation code.
  void paintHand(Canvas canvas, ProjectSettings settings, InkHandPose pose) =>
      _paintInkHand(canvas, store, settings, pose);

  Future<ui.Image> frame(
    ProjectPlan plan,
    double t, {
    double? scale,
    bool hideHand = false,
    ExportSample? exportSample,
  }) async {
    final size = scale == null
        ? plan.project.settings.outputSize
        : plan.project.settings.size * scale;
    final recorder = ui.PictureRecorder();
    paintProject(
      Canvas(recorder),
      size,
      plan,
      t,
      hideHand: hideHand,
      exportSample: exportSample,
      usePreviewCache: false,
    );
    final picture = recorder.endRecording();
    try {
      return await picture.toImage(size.width.round(), size.height.round());
    } finally {
      picture.dispose();
    }
  }
}
