part of 'editor_grant.dart';

/// Both cursors belong to the most recent context read on this grant.
final class _GrantPages {
  _GrantPages(this.session);
  final _GrantSession session;
  ({String cursor, String sceneId, int offset})? _scenePage;
  String? _cursor;
  int _offset = 0;

  Map<String, dynamic> read({String? cursor}) {
    if (!session.active) throw ReadFailure.revoked;
    final state = session.editor.state;
    final plan = state.plan;
    if (state.busy || plan == null || !identical(plan.project, state.project)) {
      throw ReadFailure.busy;
    }
    if (state.selection.length > EditorGrant.maxSelection) {
      throw ReadFailure.tooLarge;
    }
    final EditorContext snapshot;
    if (cursor == null) {
      snapshot = session.capture();
      _scenePage = null;
      _offset = 0;
    } else {
      if (cursor != _cursor) throw ReadFailure.staleCursor;
      snapshot = session.requireSnapshot(session.snapshotId);
    }
    final size = snapshot.project.settings.size;
    final end = min(plan.segments.length, _offset + EditorGrant.pageSize);
    final scenes = [
      for (final segment in plan.segments.getRange(_offset, end))
        {
          'id': segment.plan.scene.id,
          'startSeconds': segment.start,
          'graphicCount': segment.plan.scene.graphics.length,
        },
    ];
    _offset = end;
    _cursor = end < plan.segments.length ? newGrantSecret() : null;
    if (_cursor == null) session.finishMetadata();
    return {
      'snapshotId': session.snapshotId,
      'revision': snapshot.revision,
      'access': session.access.name,
      'canvasWidth': size.width,
      'canvasHeight': size.height,
      'durationSeconds': plan.duration,
      'sceneCount': plan.segments.length,
      'activeSceneId': snapshot.sceneId,
      'activeSceneNumber': state.sceneIndex + 1,
      'selectedGraphicIds': snapshot.selection.toList(),
      'scenes': scenes,
      if (_cursor != null) 'nextCursor': _cursor,
    };
  }

  Map<String, dynamic> scene(
    String snapshotId,
    String sceneId, {
    String? cursor,
    int limit = EditorGrant.pageSize,
  }) {
    final plan = session.planFor(snapshotId);
    if (limit < 1 || limit > EditorGrant.pageSize) {
      throw ReadFailure.invalidTarget;
    }
    final page = _scenePage;
    if (cursor != null &&
        (page == null || page.cursor != cursor || page.sceneId != sceneId)) {
      throw ReadFailure.staleCursor;
    }
    final matches = plan.segments
        .where((s) => s.plan.scene.id == sceneId)
        .take(2)
        .toList();
    if (matches.length != 1) throw ReadFailure.invalidTarget;
    final segment = matches.single;
    final scene = segment.plan.scene;
    final offset = cursor == null ? 0 : page!.offset;
    final end = offset + limit;
    _scenePage =
        end <
            max(
              scene.graphics.length,
              max(scene.cameras.length, scene.audioClips.length),
            )
        ? (cursor: newGrantSecret(), sceneId: sceneId, offset: end)
        : null;
    return inspectScenePage(
      segment,
      snapshotId: snapshotId,
      offset: offset,
      limit: limit,
      nextCursor: _scenePage?.cursor,
    );
  }
}
