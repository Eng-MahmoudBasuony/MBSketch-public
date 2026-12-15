import 'package:flutter/widgets.dart';

import '../../../../../app/di/library_dependencies.dart';
import '../../../../../core/platform/file_picker_memory.dart';
import '../../../../../core/rendering/artwork.dart';
import '../../../../script_studio/domain/use_cases/script_scene_result_operation.dart';
import '../../../../script_studio/presentation/studio/script_studio_route.dart';
import '../../../../video_director/presentation/director/video_director_route.dart';
import '../../../domain/document/editor_cubit.dart';

final class StudioActions {
  const StudioActions({
    required this.context,
    required this.editor,
    required this.picker,
    required this.art,
    required this.stopIfPlaying,
    required this.save,
    required this.export,
  });

  final BuildContext Function() context;
  final EditorCubit editor;
  final FilePickerMemory picker;
  final ArtworkStore art;
  final VoidCallback stopIfPlaying;
  final Future<bool> Function() save;
  final Future<void> Function() export;

  Future<void> showVideoDirector() async {
    stopIfPlaying();
    await openVideoDirector(
      context(),
      editor: editor,
      picker: picker,
      save: save,
      export: export,
    );
  }

  Future<void> showScriptStudio() async {
    stopIfPlaying();
    final owner = context();
    final project = editor.state.project;
    final scenes = await openScriptStudio(
      owner,
      project,
      art,
      startWithReference: true,
    );
    ScriptSceneResultOperation(editor)
        .apply(scenes, projectId: project.id, isOpen: owner.mounted);
  }

  Future<void> addTemplate(String name) => addBuiltInTemplate(editor, name);
}
