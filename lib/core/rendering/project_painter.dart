part of 'renderer.dart';

extension _ProjectPainter on DoodleRenderer {
  void _paintProject(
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
}
