import '../../domain/editor_context.dart';
import '../editor_cubit.dart';

/// Borrows the document owner. Scope validity is evaluated when requested, so a
/// host can keep its existing live selection/request policy across an await.
class ReadEditorContext {
  const ReadEditorContext(this.editor);

  final EditorCubit editor;

  EditorContext call() => EditorContext(
    project: editor.state.project,
    epoch: editor.documentEpoch,
    revision: editor.state.revision,
    sceneId: editor.state.scene.id,
    selection: editor.state.selection,
  );

  bool isCurrent(
    EditorContext source, {
    DocumentEditScope scope = DocumentEditScope.project,
  }) {
    if (editor.isClosed ||
        !identical(source.project, editor.state.project) ||
        source.epoch != editor.documentEpoch ||
        source.revision != editor.state.revision) {
      return false;
    }
    if (scope != DocumentEditScope.project &&
        source.sceneId != editor.state.scene.id) {
      return false;
    }
    return scope != DocumentEditScope.selection ||
        (source.selection.length == editor.state.selection.length &&
            source.selection.containsAll(editor.state.selection));
  }
}
