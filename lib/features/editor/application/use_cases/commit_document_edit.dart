import '../../domain/prepared_document_edit.dart';
import '../editor_cubit.dart';
import 'read_editor_context.dart';

/// Rechecks applicability immediately before the existing document commit.
/// EditorCubit continues owning history and committed-plan rebuilding.
class CommitDocumentEdit {
  const CommitDocumentEdit(this.editor);

  final EditorCubit editor;

  bool call(
    PreparedDocumentEdit proposal, {
    required bool Function() isCurrent,
  }) {
    if (!PreparedDocumentEdit.acceptsSceneIndex(
          proposal.project,
          proposal.sceneIndex ?? editor.state.sceneIndex,
        ) ||
        !ReadEditorContext(editor).isCurrent(proposal.source) ||
        !isCurrent()) {
      return false;
    }
    if (proposal.isNoOp) return true;
    final revision = editor.state.revision;
    editor.change(proposal.project, sceneIndex: proposal.sceneIndex);
    // The owner may reject a candidate using its existing domain validation.
    // Observe acceptance instead of duplicating those rules here.
    return identical(editor.state.project, proposal.project) &&
        editor.state.revision == revision + 1;
  }
}
