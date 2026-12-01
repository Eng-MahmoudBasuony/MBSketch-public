import '../../data/built_in_templates.dart';
import '../../../editor/application/editor_cubit.dart';

/// Applies prepared starter content using the editor current at completion.
/// Preparation, IDs, history and suggested-music policy keep their existing
/// owners; this operation borrows the editor and owns no resources.
class TemplateAdditionOperation {
  TemplateAdditionOperation(this.editor);

  final EditorCubit editor;

  Future<void> run(String name) async {
    final scene = await BuiltInTemplates.load(name);
    final suggestedMusic = await BuiltInTemplates.suggestedMusic(name);
    editor.addScene(template: scene);
    final project = BuiltInTemplates.applySuggestedMusic(
      editor.state.project,
      suggestedMusic,
    );
    if (!identical(project, editor.state.project)) {
      editor.change(project);
    }
  }
}
