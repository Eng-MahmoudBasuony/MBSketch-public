import 'dart:convert';
import 'dart:math';

import '../../../core/document/domain/pen_ink.dart';
import '../../../core/rendering/renderer.dart';
import '../../../core/rendering/timeline.dart';
import '../../editor/domain/document/editor_cubit.dart';
import '../../editor/domain/editor_context.dart';
import '../../editor/domain/use_cases/read_editor_context.dart';
import 'narration/narrate_storyboard.dart';
import 'narration/narration_services.dart';
import 'editor_edits.dart';
import 'brand_style.dart';
import 'style_images.dart';
import 'drawing_style.dart';
import 'preview_frame.dart';
import 'scene_inspection.dart';

part 'grant_pages.dart';
part 'grant_previews.dart';
part 'grant_session.dart';
part 'grant_video.dart';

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

/// One opt-in for one loaded document. All tools go through this grant.
final class EditorGrant {
  EditorGrant(
    EditorCubit editor, {
    bool visual = false,
    this.client = DesktopClient.codex,
    EditAccess access = EditAccess.readOnly,
    this.onReview,
    NarrationServices? narration,
  }) : _session = _GrantSession(editor, visual, access, onReview, narration);

  static const snapshotLifetime = Duration(minutes: 2);
  static const defaultEdge = 960;
  static const maxEdge = 1280;
  static const minEdge = 64;
  static const pageSize = 32;
  static const maxSelection = 512;

  final DesktopClient client;
  final void Function(EditorEdits)? onReview;
  final _GrantSession _session;
  late final _pages = _GrantPages(_session);
  EditorEdits get edits => _session.edits;
  late final _previews = _GrantPreviews(_session, edits);

  bool get active => _session.active;
  bool get visual => _session.visual;
  EditAccess get access => _session.access;
  bool get canEdit => _session.canEdit;

  void revoke() {
    _session.revoke();
    _previews.clear();
  }

  Map<String, dynamic> read({String? cursor}) => _pages.read(cursor: cursor);

  Map<String, dynamic> scene(
    String snapshotId,
    String sceneId, {
    String? cursor,
    int limit = pageSize,
  }) => _pages.scene(snapshotId, sceneId, cursor: cursor, limit: limit);

  Map<String, dynamic> inspectDrawing(
    String snapshotId,
    String graphicId,
    String tool,
  ) {
    final plan = _session.planFor(snapshotId);
    final layer = _session.drawingLayer(plan, graphicId);
    return DrawingStyle(layer, plan.project.settings).inspect(tool);
  }

  Future<PreviewFrame> frame(
    String snapshotId,
    double seconds, {
    int maxEdgePx = defaultEdge,
    required bool Function() cancelled,
  }) => _previews.frame(
    snapshotId,
    seconds,
    maxEdgePx: maxEdgePx,
    cancelled: cancelled,
  );

  Future<({PreviewFrame frame, double seconds})> drawingFrame(
    String snapshotId,
    String graphicId,
    double progress,
    String? proposalId, {
    required bool Function() cancelled,
  }) => _previews.drawingFrame(
    snapshotId,
    graphicId,
    progress,
    proposalId,
    cancelled: cancelled,
  );

  Future<Map<String, dynamic>> changeDuration(
    String snapshotId,
    String graphicId,
    double seconds, {
    required bool Function() cancelled,
  }) => _session.change(
    snapshotId,
    graphicId,
    'set_graphic_duration',
    seconds: seconds,
    cancelled: cancelled,
  );

  Future<Map<String, dynamic>> changeDrawing(
    String snapshotId,
    String graphicId,
    String tool,
    Map<String, dynamic> args, {
    required bool Function() cancelled,
  }) => _session.change(
    snapshotId,
    graphicId,
    tool,
    args: args,
    cancelled: cancelled,
  );
}
