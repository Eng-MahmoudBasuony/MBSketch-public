import 'package:flutter/foundation.dart';

import '../domain/project.dart';
import '../features/reference_studio/reference_scene_repair.dart';
import 'editor_cubit.dart';
import '../features/design_profiles/domain/project_design_profiles.dart';

/// Applies completed studio results to the current project using existing
/// reference repair/idempotence policy. Borrows the editor; owns no resources.
class ScriptSceneResultOperation {
  ScriptSceneResultOperation(this.editor);
  final EditorCubit editor;

  bool apply(
    List<Scene>? scenes, {
    required String projectId,
    required bool isOpen,
  }) {
    if (!isOpen ||
        scenes == null ||
        scenes.isEmpty ||
        editor.state.project.id != projectId) {
      return false;
    }
    final existing = editor.state.project.scenes;
    final updated = applyReferenceSceneResults(existing, scenes);
    if (listEquals(existing, updated)) return false;
    editor.change(embedSceneDesignProfiles(editor.state.project, updated));
    if (updated.length > existing.length) editor.selectScene(existing.length);
    return true;
  }
}
