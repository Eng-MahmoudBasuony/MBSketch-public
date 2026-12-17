import 'dart:convert';
import 'dart:math';

import '../../../core/rendering/renderer.dart';
import '../../../core/rendering/timeline.dart';
import '../../editor/domain/document/editor_cubit.dart';
import '../../editor/domain/editor_context.dart';
import '../../editor/domain/use_cases/read_editor_context.dart';
import 'editor_edits.dart';
import 'drawing_style.dart';
import 'preview_frame.dart';
import 'scene_inspection.dart';

String newGrantSecret() {
  final random = Random.secure();
  return base64Url.encode(List.generate(32, (_) => random.nextInt(256)));
}

enum DesktopClient { codex, claude, cursor }

abstract interface class EditorEndpoint {
  Uri get url;
  String get token;
  Future<void> close();
}

abstract interface class DesktopActivity {
  Stream<void> get reads;
}

enum ReadFailure {
  revoked,
  busy,
  staleCursor,
  tooLarge,
  invalidTarget,
  cancelled,
  renderFailed,
}

/// One opt-in for one loaded document. Only visual grants can share text and rendered pixels. The newest page cursor expires on edits and selection changes.
final class EditorGrant {
  EditorGrant(
    this._editor, {
    this.visual = false,
    this.client = DesktopClient.codex,
    this.access = EditAccess.readOnly,
    this.onReview,
  }) : _epoch = _editor.documentEpoch;

  final EditorCubit _editor;
  final bool visual;
  final DesktopClient client;
  final EditAccess access;
  final void Function(EditorEdits)? onReview;
  late final edits = EditorEdits(_editor, access, () => active, onReview);
  Future<Map<String, dynamic>> changeDuration(
    String snapshotId,
    String graphicId,
    double seconds, {
    required bool Function() cancelled,
  }) {
    if (access == EditAccess.readOnly || !visual) {
      throw const EditFailure('READ_ONLY');
    }
    final plan = _plan(snapshotId);
    return edits.request(
      source: _snapshot!,
      plan: plan,
      id: newGrantSecret(),
      graphicId: graphicId,
      seconds: seconds,
      current: () =>
          active &&
          !cancelled() &&
          snapshotId == _snapshotId &&
          _age.elapsed < snapshotLifetime,
    );
  }

  Map<String, dynamic> inspectDrawing(
    String snapshotId,
    String graphicId,
    String tool,
  ) {
    final plan = _plan(snapshotId);
    final layer = _drawingLayer(plan, graphicId);
    return DrawingStyle(layer, plan.project.settings).inspect(tool);
  }

  GraphicPlan _drawingLayer(ProjectPlan plan, String graphicId) {
    final matches = plan.segments[_editor.state.sceneIndex].plan.graphics.where(
      (g) => g.graphic.id == graphicId,
    );
    if (matches.length != 1) throw ReadFailure.invalidTarget;
    return matches.single;
  }

  Future<Map<String, dynamic>> changeDrawing(
    String snapshotId,
    String graphicId,
    String tool,
    Map<String, dynamic> args, {
    required bool Function() cancelled,
  }) {
    if (access == EditAccess.readOnly || !visual) {
      throw const EditFailure('READ_ONLY');
    }
    final plan = _plan(snapshotId);
    return edits.request(
      source: _snapshot!,
      plan: plan,
      id: newGrantSecret(),
      graphicId: graphicId,
      tool: tool,
      args: args,
      current: () =>
          active &&
          !cancelled() &&
          snapshotId == _snapshotId &&
          _age.elapsed < snapshotLifetime,
    );
  }

  Future<({PreviewFrame frame, double seconds})> drawingFrame(
    String snapshotId,
    String graphicId,
    double progress,
    String? proposalId, {
    required bool Function() cancelled,
  }) async {
    final live = _plan(snapshotId);
    final plan = proposalId == null ? live : edits.previewPlan(proposalId);
    final layer = _drawingLayer(plan, graphicId);
    final seconds =
        plan.segments[_editor.state.sceneIndex].contentStart +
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
        DoodleRenderer(_editor.artworks),
        plan,
        seconds,
        defaultEdge,
      );
      if (cancelled() ||
          !identical(live, _plan(snapshotId)) ||
          !identical(plan, edits.previewPlan(proposalId))) {
        throw ReadFailure.cancelled;
      }
      return (frame: result, seconds: seconds);
    } finally {
      _rendering = false;
    }
  }

  bool _rendering = false;
  final _frames = PreviewFrameCache();
  ({String cursor, String sceneId, int offset})? _scenePage;
  final _age = Stopwatch();
  static const snapshotLifetime = Duration(minutes: 2);
  static const defaultEdge = 960;
  static const maxEdge = 1280;
  static const minEdge = 64;
  final int _epoch;
  bool _revoked = false;
  EditorContext? _snapshot;
  String? _cursor;
  int _offset = 0;
  String _snapshotId = '';
  static const pageSize = 32;
  static const maxSelection = 512;

  bool get active =>
      !_revoked && !_editor.isClosed && _editor.documentEpoch == _epoch;

  void revoke() {
    if (_revoked) return;
    _revoked = true;
    edits.dispose();
    _frames.clear();
    _snapshot = null;
  }

  Map<String, dynamic> read({String? cursor}) {
    if (!active) throw ReadFailure.revoked;
    final reader = ReadEditorContext(_editor);
    final state = _editor.state;
    final plan = state.plan;
    if (state.busy || plan == null || !identical(plan.project, state.project)) {
      throw ReadFailure.busy;
    }
    if (state.selection.length > maxSelection) throw ReadFailure.tooLarge;
    if (cursor == null) {
      _snapshot = reader();
      _age
        ..reset()
        ..start();
      _scenePage = null;
      _snapshotId = newGrantSecret();
      _offset = 0;
    } else if (_age.elapsed >= snapshotLifetime ||
        cursor != _cursor ||
        _snapshot == null ||
        !reader.isCurrent(_snapshot!, scope: DocumentEditScope.selection)) {
      throw ReadFailure.staleCursor;
    }
    final snapshot = _snapshot!;
    final size = snapshot.project.settings.size;
    final end = min(plan.segments.length, _offset + pageSize);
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
    if (_cursor == null && !visual) _snapshot = null;
    return {
      'snapshotId': _snapshotId,
      'revision': snapshot.revision,
      'access': access.name,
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

  ProjectPlan _plan(String snapshotId) {
    if (!active || !visual) throw ReadFailure.revoked;
    final snapshot = _snapshot;
    if (snapshot == null ||
        snapshotId != _snapshotId ||
        _age.elapsed >= snapshotLifetime ||
        !ReadEditorContext(_editor)
            .isCurrent(snapshot, scope: DocumentEditScope.selection)) {
      throw ReadFailure.staleCursor;
    }
    final state = _editor.state;
    final plan = state.plan;
    if (state.busy ||
        plan == null ||
        !identical(plan.project, snapshot.project)) {
      throw ReadFailure.busy;
    }
    return plan;
  }

  Map<String, dynamic> scene(
    String snapshotId,
    String sceneId, {
    String? cursor,
    int limit = pageSize,
  }) {
    final plan = _plan(snapshotId);
    if (limit < 1 || limit > pageSize) throw ReadFailure.invalidTarget;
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

  Future<PreviewFrame> frame(
    String snapshotId,
    double seconds, {
    int maxEdgePx = defaultEdge,
    required bool Function() cancelled,
  }) async {
    final plan = _plan(snapshotId);
    if (!seconds.isFinite ||
        seconds < 0 ||
        seconds > plan.duration ||
        maxEdgePx < minEdge ||
        maxEdgePx > maxEdge) {
      throw ReadFailure.invalidTarget;
    }
    if (_rendering) throw ReadFailure.busy;
    if (cancelled()) throw ReadFailure.cancelled;
    final cached = _frames.lookup(plan, seconds, maxEdgePx);
    if (cached != null) return cached;
    _rendering = true;
    try {
      final frame = await previewFrame(
        DoodleRenderer(_editor.artworks),
        plan,
        seconds,
        maxEdgePx,
      );
      if (cancelled()) throw ReadFailure.cancelled;
      if (!identical(plan, _plan(snapshotId))) throw ReadFailure.staleCursor;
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
