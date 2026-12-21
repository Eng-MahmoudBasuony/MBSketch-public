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
    final directed =
        !editing &&
        !completedArtwork &&
        settings.hand != 4 &&
        scene.scene.sourceJson[handClearanceKey] == true;
    final shape = directed && scene.scene.sourceJson[gripTrackKey] == true
        ? gripShape(store, settings)
        : null;
    final track = shape == null ? null : GripTrack.forScene(scene, size, shape);
    final contact = scene.scene.sourceJson[handContactKey] == true;
    final framing =
        contact &&
            track != null &&
            settings.hand < 4 &&
            settings.entrance == Entrance.handDrawn &&
            track.supportsFraming
        ? HandFraming.forTrack(scene, track)
        : null;
    var zoom = 1.0;
    var viewport = Offset.zero & size;
    if (!editing) {
      final original = scene.cameraTimeline.resolve(size, time);
      final camera = framing?.camera(original, time) ?? original;
      viewport = (-camera.translate / camera.scale) & (size / camera.scale);
      canvas.translate(camera.translate.dx, camera.translate.dy);
      zoom = camera.scale;
      canvas.scale(zoom);
    }
    InkHandPose? ink(Canvas target, bool hand) => paintInk(
      target,
      settings,
      scene.paintOrder,
      time,
      explanation: editing || completedArtwork
          ? null
          : ExplanationTrack.forScene(scene),
      editing: editing,
      completedArtwork: completedArtwork,
      showHand: hand,
      usePreviewCache: usePreviewCache,
    );
    if (showHand && directed) {
      final raw = ink(canvas, false);
      final drawn = raw == null ? null : framing?.adapt(raw, time) ?? raw;
      final travel =
          drawn == null &&
              contact &&
              track != null &&
              settings.hand < 4 &&
              settings.entrance == Entrance.handDrawn
          ? handPassage(
              scene,
              track,
              viewport,
              time,
              settings.videoRate.fps,
              framing: framing,
            )
          : null;
      final pose = drawn ?? travel?.pose;
      if (pose != null) {
        if (contact && track != null) {
          paintContactHand(
            canvas,
            viewport,
            track,
            zoom,
            travel?.contactTime ?? time,
            pose,
            (target, hand) => paintHand(target, settings, hand),
            croppedWrist: settings.hand < 4,
            turn: travel?.turn ?? 0,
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
    } else {
      ink(canvas, showHand);
    }
    canvas.restore();
  }
}
