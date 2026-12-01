part of 'scene_settings_cubit.dart';

class SceneSettingsState {
  const SceneSettingsState({
    required this.scene,
    this.error,
    this.status = SceneSettingsStatus.editing,
  });
  final Scene scene;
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
    error: error,
    status: status ?? this.status,
  );
}
