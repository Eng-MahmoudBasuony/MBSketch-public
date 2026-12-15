import '../../../../core/document/domain/project.dart';
import '../../../editor/domain/document/editor_cubit.dart';

/// Applies prepared starter content using the editor current at completion.
/// Preparation, IDs, history and suggested-music policy keep their existing
/// owners; this operation borrows the editor and owns no resources.
class TemplateAdditionOperation {
  TemplateAdditionOperation(
    this.editor, {
    required this.load,
    required this.suggestedMusic,
    required this.applySuggestedMusic,
  });
  final Future<Scene> Function(String) load;
  final Future<AudioClip?> Function(String) suggestedMusic;
  final DoodleProject Function(DoodleProject, AudioClip?) applySuggestedMusic;

  final EditorCubit editor;

  Future<void> run(String name) async {
    final scene = await load(name);
    final music = await suggestedMusic(name);
    editor.addScene(template: scene);
    final project = applySuggestedMusic(editor.state.project, music);
    if (!identical(project, editor.state.project)) {
      editor.change(project);
    }
  }
}
