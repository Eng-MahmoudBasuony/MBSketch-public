part of 'editor_grant.dart';

enum ReadFailure {
  revoked,
  busy,
  staleCursor,
  tooLarge,
  invalidTarget,
  cancelled,
  renderFailed,
}

/// Bound to one editor document, even when the same editor opens another file.
final class _GrantSession {
  _GrantSession(this.editor, this.visual, this.access, this.onReview)
    : _epoch = editor.documentEpoch;

  final EditorCubit editor;
  final bool visual;
  final EditAccess access;
  final void Function(EditorEdits)? onReview;
  late final edits = EditorEdits(editor, access, () => active, onReview);
  final int _epoch;
  final _age = Stopwatch();
  bool _revoked = false;
  EditorContext? _snapshot;
  String snapshotId = '';

  bool get active =>
      !_revoked && !editor.isClosed && editor.documentEpoch == _epoch;
  bool get canEdit => visual && access != EditAccess.readOnly;

  void revoke() {
    if (_revoked) return;
    _revoked = true;
    edits.dispose();
    _age.stop();
    _snapshot = null;
  }

  EditorContext capture() {
    final snapshot = ReadEditorContext(editor)();
    _snapshot = snapshot;
    snapshotId = newGrantSecret();
    _age
      ..reset()
      ..start();
    return snapshot;
  }

  void finishMetadata() {
    if (!visual) _snapshot = null;
  }

  bool current(String id) =>
      active && id == snapshotId && _age.elapsed < EditorGrant.snapshotLifetime;

  EditorContext requireSnapshot(String id) {
    final snapshot = _snapshot;
    if (snapshot == null ||
        !current(id) ||
        !ReadEditorContext(editor)
            .isCurrent(snapshot, scope: DocumentEditScope.selection)) {
      throw ReadFailure.staleCursor;
    }
    return snapshot;
  }

  ProjectPlan planFor(String id) {
    if (!active || !visual) throw ReadFailure.revoked;
    final snapshot = requireSnapshot(id);
    final state = editor.state;
    final plan = state.plan;
    if (state.busy ||
        plan == null ||
        !identical(plan.project, snapshot.project)) {
      throw ReadFailure.busy;
    }
    return plan;
  }

  GraphicPlan drawingLayer(ProjectPlan plan, String graphicId) {
    final matches = plan.segments[editor.state.sceneIndex].plan.graphics.where(
      (g) => g.graphic.id == graphicId,
    );
    if (matches.length != 1) throw ReadFailure.invalidTarget;
    return matches.single;
  }

  Future<Map<String, dynamic>> change(
    String snapshotId,
    String graphicId,
    String tool, {
    double? seconds,
    Map<String, dynamic> args = const {},
    required bool Function() cancelled,
  }) {
    if (!canEdit) throw const EditFailure('READ_ONLY');
    final plan = planFor(snapshotId);
    return edits.request(
      source: _snapshot!,
      plan: plan,
      id: newGrantSecret(),
      graphicId: graphicId,
      seconds: seconds,
      tool: tool,
      args: args,
      current: () => current(snapshotId) && !cancelled(),
    );
  }
}
