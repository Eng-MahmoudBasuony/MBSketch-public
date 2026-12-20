part of 'editor_edits.dart';

extension CommitVideoRepair on EditorEdits {
  void commitRepair(
    String id,
    String nextId,
    ProjectPlan updated,
    Map<String, Object> review,
  ) {
    _requireAvailable();
    final previous = status(id);
    if (access != EditAccess.full ||
        previous['operation'] != 'create_video' ||
        previous['status'] != 'applied' ||
        previous['revision'] != editor.state.revision) {
      throw const EditFailure('STALE_CONTEXT');
    }
    final source = ReadEditorContext(editor)();
    final edit = PreparedDocumentEdit(
      source: source,
      project: updated.project,
      plan: updated,
    );
    if (edit.isNoOp ||
        !CommitDocumentEdit(editor)(edit, isCurrent: () => _current(source))) {
      throw const EditFailure('STALE_CONTEXT');
    }
    _result = {
      ...previous,
      'proposalId': nextId,
      'revision': editor.state.revision,
      'repairRound': (previous['repairRound'] as int? ?? 0) + 1,
      'qualityReview': review,
    };
    preview = null;
  }
}
