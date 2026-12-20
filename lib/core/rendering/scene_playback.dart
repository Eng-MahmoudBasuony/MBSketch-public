part of 'renderer.dart';

extension _ScenePlayback on DoodleRenderer {
  void _paintScene(
    Canvas canvas,
    ProjectSettings settings,
    ScenePlan scene,
    double time,
    bool editing,
    bool completedArtwork,
    bool showHand,
    bool usePreviewCache,
  ) {
    final size = settings.size;
    BoardBackgroundPainter.paint(canvas, size, settings);
    canvas.save();
    var zoom = 1.0;
    if (!editing) {
      final camera = scene.cameraTimeline.resolve(size, time);
      canvas.translate(camera.translate.dx, camera.translate.dy);
      zoom = camera.scale;
      canvas.scale(zoom);
    }
    InkHandPose? ink(Canvas target, bool hand) => paintInk(
      target,
      settings,
      scene.paintOrder,
      time,
      editing: editing,
      completedArtwork: completedArtwork,
      showHand: hand,
      usePreviewCache: usePreviewCache,
    );
    if (showHand &&
        !editing &&
        !completedArtwork &&
        settings.hand != 4 &&
        scene.scene.sourceJson[handClearanceKey] == true) {
      final shape = scene.scene.sourceJson[gripTrackKey] == true
          ? gripShape(store, settings)
          : null;
      final viewport = gripViewport(scene, size, time);
      final contact =
          shape != null && scene.scene.sourceJson[handContactKey] == true;
      if (contact) canvas.saveLayer(viewport, Paint());
      try {
        final pose = ink(canvas, false);
        if (pose != null) {
          final track = shape == null
              ? null
              : GripTrack.forScene(scene, size, shape);
          if (contact && track != null) {
            paintContactHand(
              canvas,
              viewport,
              track,
              zoom,
              time,
              pose,
              (target) => paintHand(target, settings, pose),
              croppedWrist: settings.hand < 4,
            );
          } else {
            paintClearHand(
              canvas,
              size,
              zoom,
              pose,
              scene.graphics,
              time,
              () => paintHand(canvas, settings, pose),
              track: track,
              viewport: viewport,
            );
          }
        }
      } finally {
        if (contact) canvas.restore();
      }
    } else {
      ink(canvas, showHand);
    }
    canvas.restore();
  }
}
