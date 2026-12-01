import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/timeline.dart';
import '../../domain/editor_context.dart';
import '../../domain/prepared_document_edit.dart';
import '../editor_cubit.dart';
import 'read_editor_context.dart';

/// Prepares the same shared plan used by preview/export. The operation retains
/// no pending proposal or cache. Its caller supplies the existing operation's
/// applicability/cancellation policy and owns the returned proposal.
class PrepareDocumentEdit {
  const PrepareDocumentEdit(this.editor);

  final EditorCubit editor;

  Future<PreparedDocumentEdit?> call({
    required EditorContext source,
    required DoodleProject candidate,
    required bool Function() isCurrent,
    int? sceneIndex,
  }) async {
    bool current() =>
        ReadEditorContext(editor).isCurrent(source) && isCurrent();

    if (!PreparedDocumentEdit.acceptsSceneIndex(
          candidate,
          sceneIndex ?? editor.state.sceneIndex,
        ) ||
        !current()) {
      return null;
    }
    if (identical(candidate, source.project)) {
      return PreparedDocumentEdit(
        source: source,
        project: candidate,
        plan: null,
        sceneIndex: sceneIndex,
      );
    }
    // Preserve the existing preparation policy: finish borrowed artwork work,
    // then reject an obsolete result. Do not dispose a shared cache on cancel.
    final plan = await ProjectPlan.build(candidate, editor.artworks);
    if (!current()) return null;
    return PreparedDocumentEdit(
      source: source,
      project: candidate,
      plan: plan,
      sceneIndex: sceneIndex,
    );
  }
}
