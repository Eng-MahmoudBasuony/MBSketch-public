import 'dart:convert';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../domain/project.dart';
import 'editor_cubit.dart';

const sceneSettingsConflict =
    'Scene settings changed. Reopen this dialog to review the latest values.';

enum SceneSettingsStatus { editing, applied, cancelled }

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

/// Owns a local settings draft; the borrowed editor owns document history.
/// Nested narration edits commit separately and are retained on Apply/Cancel.
class SceneSettingsCubit extends Cubit<SceneSettingsState> {
  SceneSettingsCubit(this.editor)
    : source = editor.state.scene,
      epoch = editor.documentEpoch,
      super(SceneSettingsState(scene: editor.state.scene));
  final EditorCubit editor;
  final Scene source;
  final int epoch;

  void update(Scene value) {
    if (!isClosed && !state.finished && value.id == source.id) {
      emit(state.copyWith(scene: value));
    }
  }

  bool cancel() {
    if (isClosed || state.finished) return false;
    emit(state.copyWith(status: SceneSettingsStatus.cancelled));
    return true;
  }

  bool apply() {
    if (isClosed || state.finished) return false;
    if (editor.isClosed ||
        editor.documentEpoch != epoch ||
        editor.state.scene.id != source.id) {
      emit(state.copyWith(error: sceneSettingsConflict));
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
      emit(state.copyWith(error: sceneSettingsConflict));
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
      emit(state.copyWith(status: SceneSettingsStatus.applied));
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
    emit(state.copyWith(status: SceneSettingsStatus.applied));
    return true;
  }
}

String _cameras(Scene scene) =>
    jsonEncode(scene.cameras.map((c) => c.toJson()).toList());
bool _camerasEqual(List<CameraMove> a, List<CameraMove> b) =>
    identical(a, b) ||
    jsonEncode(a.map((c) => c.toJson()).toList()) ==
        jsonEncode(b.map((c) => c.toJson()).toList());
