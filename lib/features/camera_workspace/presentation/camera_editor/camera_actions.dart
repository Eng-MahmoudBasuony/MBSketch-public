import '../../domain/camera_edit_validation.dart';
import '../../../../core/document/domain/project.dart';
import '../../../focus/domain/focus_effect.dart';

/// Camera commands preserve unrelated clips, metadata and the existing focus
/// conflict policy. The document controller owns committing their result.
Scene removeCamera(Scene scene, CameraMove camera) {
  final focus = FocusEffect.of(camera);
  return scene.copyWith(
    cameras: focus == null
        ? scene.cameras.where((c) => c.id != camera.id).toList()
        : FocusEffect.remove(scene, focus.id),
  );
}

Scene toggleCamera(Scene scene, CameraMove camera) {
  final focus = FocusEffect.of(camera);
  final enabled = !camera.enabled;
  if (focus != null) {
    return scene.copyWith(
      cameras: FocusEffect.setEnabled(scene, focus.id, enabled),
    );
  }
  final values = {...camera.toJson(), 'FlutterFocusDisabled': !enabled};
  if (enabled) validateCameraEdit(values, removeCamera(scene, camera));
  return scene.copyWith(
    cameras: scene.cameras
        .map((c) => c.id == camera.id ? CameraMove.fromJson(values) : c)
        .toList(),
  );
}

Scene duplicateCamera(
  Scene scene,
  ProjectSettings settings,
  CameraMove camera,
) {
  final focus = FocusEffect.of(camera);
  if (focus == null) {
    final values = {
      ...camera.toJson(),
      'FlutterId': newId(),
      'StartTime': camera.end,
      'EndTime': camera.end + camera.end - camera.start,
    };
    final copy = validateCameraEdit(values, scene);
    return scene.copyWith(cameras: [...scene.cameras, copy]);
  }
  final copy = FocusEffect.selection(
    id: newId(),
    targetIds: focus.targetIds,
    start: focus.end,
    transition: focus.transition,
    hold: focus.hold,
    returnToStart: focus.returnToStart,
    padding: focus.padding,
    returnDuration: focus.returnDuration,
    enabled: focus.enabled,
    framing: focus.framing,
  );
  return scene.copyWith(
    cameras: [
      ...scene.cameras,
      ...copy.compile(scene, settings).map((move) {
        final prior = scene.cameras
            .where(
              (c) =>
                  FocusEffect.of(c)?.id == focus.id &&
                  c.sourceJson['FlutterFocusRole'] ==
                      move.sourceJson['FlutterFocusRole'],
            )
            .firstOrNull;
        return CameraMove.fromJson({...?prior?.toJson(), ...move.toJson()});
      }),
    ],
  );
}
