part of 'editor_grant.dart';

/// Live and proposed renders share one busy flag. Only live frames are cached.
final class _GrantPreviews {
  _GrantPreviews(this.session, this.edits);
  final _GrantSession session;
  final EditorEdits edits;
  bool _rendering = false;
  final _frames = PreviewFrameCache();

  void clear() => _frames.clear();

  Future<({PreviewFrame frame, double seconds})> drawingFrame(
    String snapshotId,
    String graphicId,
    double progress,
    String? proposalId, {
    required bool Function() cancelled,
  }) async {
    final live = session.planFor(snapshotId);
    final plan = proposalId == null ? live : edits.previewPlan(proposalId);
    final layer = session.drawingLayer(plan, graphicId);
    final seconds =
        plan.segments[session.editor.state.sceneIndex].contentStart +
        layer.start +
        layer.duration * progress;
    if (!progress.isFinite || progress < 0 || progress > 1) {
      throw ReadFailure.invalidTarget;
    }
    if (proposalId == null) {
      return (
        frame: await frame(snapshotId, seconds, cancelled: cancelled),
        seconds: seconds,
      );
    }
    if (_rendering) throw ReadFailure.busy;
    _rendering = true;
    try {
      final result = await previewFrame(
        DoodleRenderer(session.editor.artworks),
        plan,
        seconds,
        EditorGrant.defaultEdge,
      );
      if (cancelled() ||
          !identical(live, session.planFor(snapshotId)) ||
          !identical(plan, edits.previewPlan(proposalId))) {
        throw ReadFailure.cancelled;
      }
      return (frame: result, seconds: seconds);
    } finally {
      _rendering = false;
    }
  }

  Future<PreviewFrame> frame(
    String snapshotId,
    double seconds, {
    int maxEdgePx = EditorGrant.defaultEdge,
    required bool Function() cancelled,
  }) async {
    final plan = session.planFor(snapshotId);
    if (!seconds.isFinite ||
        seconds < 0 ||
        seconds > plan.duration ||
        maxEdgePx < EditorGrant.minEdge ||
        maxEdgePx > EditorGrant.maxEdge) {
      throw ReadFailure.invalidTarget;
    }
    if (_rendering) throw ReadFailure.busy;
    if (cancelled()) throw ReadFailure.cancelled;
    final cached = _frames.lookup(plan, seconds, maxEdgePx);
    if (cached != null) return cached;
    _rendering = true;
    try {
      final frame = await previewFrame(
        DoodleRenderer(session.editor.artworks),
        plan,
        seconds,
        maxEdgePx,
      );
      if (cancelled()) throw ReadFailure.cancelled;
      if (!identical(plan, session.planFor(snapshotId))) {
        throw ReadFailure.staleCursor;
      }
      _frames.remember(plan, seconds, maxEdgePx, frame);
      return frame;
    } on ReadFailure {
      rethrow;
    } catch (_) {
      throw ReadFailure.renderFailed;
    } finally {
      _rendering = false;
    }
  }
}
