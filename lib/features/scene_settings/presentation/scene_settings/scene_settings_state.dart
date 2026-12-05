part of 'scene_settings_cubit.dart';

class SceneSettingsState {
  SceneSettingsState({
    required this.scene,
    this.narrationName,
    this.error,
    this.status = SceneSettingsStatus.editing,
  }) : cameraEffects = _cameraEffects(scene);
  final Scene scene;
  final String? narrationName;
  final List<SceneCameraEffectItem> cameraEffects;
  final String? error;
  final SceneSettingsStatus status;
  bool get applied => status == SceneSettingsStatus.applied;
  bool get finished => status != SceneSettingsStatus.editing;
  SceneSettingsState copyWith({
    Scene? scene,
    String? error,
    SceneSettingsStatus? status,
  }) => SceneSettingsState(
    scene: scene ?? this.scene,
    narrationName: narrationName,
    error: error,
    status: status ?? this.status,
  );
}

class SceneCameraEffectItem {
  const SceneCameraEffectItem({required this.camera, required this.isFocus});
  final CameraMove camera;
  final bool isFocus;
}

List<SceneCameraEffectItem> _cameraEffects(Scene scene) {
  final items = <SceneCameraEffectItem>[];
  for (final camera in scene.cameras) {
    final focus = FocusEffect.of(camera);
    if (focus != null && !FocusEffect.isFirst(camera)) continue;
    items.add(SceneCameraEffectItem(camera: camera, isFocus: focus != null));
  }
  return List.unmodifiable(items);
}
