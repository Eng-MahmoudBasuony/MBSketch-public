import 'dart:convert';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';
import '../../../editor/domain/document/editor_cubit.dart';
import '../../../camera_workspace/domain/camera_actions.dart' as camera_actions;
import '../../../focus/domain/focus_effect.dart';

part 'scene_settings_state.dart';

const sceneSettingsConflict =
    'Scene settings changed. Reopen this dialog to review the latest values.';

enum SceneSettingsStatus { editing, applied, cancelled }

/// Identifies one nested camera edit without exposing UI or route state.
class SceneCameraEditRequest {
  const SceneCameraEditRequest._(this.scene);
  final Scene scene;
}

/// Owns a local settings draft; the borrowed editor owns document history.
/// Nested narration edits commit separately and are retained on Apply/Cancel.
class SceneSettingsCubit extends Cubit<SceneSettingsState> {
  SceneSettingsCubit(this.editor)
    : source = editor.state.scene,
      epoch = editor.documentEpoch,
      super(
        SceneSettingsState(
          scene: editor.state.scene,
          narrationName: editor.state.scene.voiceover?.name,
        ),
      );
  final EditorCubit editor;
  final Scene source;
  final int epoch;
  SceneCameraEditRequest? _cameraRequest;

  void rename(String name) => update(state.scene.copyWith(name: name));

  void transition(int value) =>
      update(state.scene.copyWith(transitionOverride: value));

  void hold(double seconds) =>
      update(state.scene.copyWith(holdDuration: seconds));

  void removeCamera(CameraMove camera) =>
      update(camera_actions.removeCamera(state.scene, camera));

  SceneCameraEditRequest? beginCameraEdit() {
    if (isClosed || state.finished || _cameraRequest != null) return null;
    return _cameraRequest = SceneCameraEditRequest._(state.scene);
  }

  bool completeCameraEdit(SceneCameraEditRequest request, Scene? updated) {
    if (!identical(_cameraRequest, request)) return false;
    _cameraRequest = null;
    if (isClosed ||
        state.finished ||
        updated == null ||
        updated.id != source.id ||
        !identical(request.scene, state.scene)) {
      return false;
    }
    update(updated);
    return true;
  }

  void cancelCameraEdit(SceneCameraEditRequest request) {
    if (identical(_cameraRequest, request)) _cameraRequest = null;
  }

  void narrationEdited() {
    if (!isClosed && !state.finished) {
      emit(_nextState());
    }
  }

  SceneSettingsState _nextState({
    Scene? scene,
    String? error,
    SceneSettingsStatus? status,
  }) => SceneSettingsState(
    scene: scene ?? state.scene,
    narrationName: editor.state.scene.voiceover?.name,
    error: error,
    status: status ?? state.status,
  );

  void update(Scene value) {
    if (!isClosed && !state.finished && value.id == source.id) {
      emit(_nextState(scene: value));
    }
  }

  bool cancel() {
    if (isClosed || state.finished) return false;
    emit(_nextState(status: SceneSettingsStatus.cancelled));
    return true;
  }

  bool apply() {
    if (isClosed || state.finished) return false;
    if (editor.isClosed ||
        editor.documentEpoch != epoch ||
        editor.state.scene.id != source.id) {
      emit(_nextState(error: sceneSettingsConflict));
      return false;
    }
    final current = editor.state.scene;
    final draft = state.scene;
    final sourceCameras = _cameras(source);
    final currentCameras = _cameras(current);
    final draftCameras = _cameras(draft);
    bool conflict<T>(T before, T now, T proposed) =>
        proposed != before && now != before && now != proposed;
    if (conflict(source.name, current.name, draft.name) ||
        conflict(
          source.transitionOverride,
          current.transitionOverride,
          draft.transitionOverride,
        ) ||
        conflict(sourceCameras, currentCameras, draftCameras)) {
      emit(_nextState(error: sceneSettingsConflict));
      return false;
    }
    final name = draft.name == source.name ? current.name : draft.name;
    final transition = draft.transitionOverride == source.transitionOverride
        ? current.transitionOverride
        : draft.transitionOverride;
    final cameras = draftCameras == sourceCameras
        ? current.cameras
        : draft.cameras;
    // Narration can extend the committed hold while this dialog remains open.
    // Preserve that extension alongside the explicitly edited local hold.
    final hold =
        (draft.holdDuration + current.holdDuration - source.holdDuration).clamp(
          0.0,
          3600.0,
        );
    if (name == current.name &&
        transition == current.transitionOverride &&
        _camerasEqual(cameras, current.cameras) &&
        hold == current.holdDuration) {
      emit(_nextState(status: SceneSettingsStatus.applied));
      return true;
    }
    editor.replaceScene(
      current.copyWith(
        name: name,
        transitionOverride: transition,
        cameras: cameras,
        holdDuration: hold,
      ),
    );
    emit(_nextState(status: SceneSettingsStatus.applied));
    return true;
  }
}

String _cameras(Scene scene) =>
    jsonEncode(scene.cameras.map((c) => c.toJson()).toList());
bool _camerasEqual(List<CameraMove> a, List<CameraMove> b) =>
    identical(a, b) ||
    jsonEncode(a.map((c) => c.toJson()).toList()) ==
        jsonEncode(b.map((c) => c.toJson()).toList());
