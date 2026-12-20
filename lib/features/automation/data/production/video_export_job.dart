import 'dart:async';

import '../../../../core/media/export_service.dart';
import '../../../../core/rendering/export_timeline.dart';
import '../../../../core/rendering/renderer.dart';
import '../../../../core/rendering/timeline.dart';
import '../../domain/editor_edits.dart';
import '../../domain/editor_grant.dart';
import 'video_delivery.dart';

/// HTTP sessions can reconnect while an encode is running. One job belongs
/// to each document grant, not to an individual transport handshake.
final _jobs = Expando<VideoExportJob>();

enum ExportAction { start, status, result, cancel }

class VideoExportJob {
  static bool running(EditorGrant grant) => _jobs[grant]?._active ?? false;
  VideoExportJob._(this.id, ProjectPlan plan)
    : _details = {
        'proposalId': id,
        'title': plan.project.title,
        'width': plan.project.settings.outputSize.width.round(),
        'height': plan.project.settings.outputSize.height.round(),
        'fps': plan.project.settings.videoRate.fps,
        'duration':
            exportFrameCount(plan) / plan.project.settings.videoRate.fps,
      };
  final Map<String, dynamic> _details;
  final _service = ExportService();
  bool _committed = false;
  final String id;
  String _status = 'running';
  int _percent = 0;
  Map<String, String> _paths = const {};

  static Map<String, dynamic> request(
    EditorGrant grant,
    String id,
    ExportAction action,
  ) {
    if (!grant.active || grant.access != EditAccess.full || !grant.visual) {
      throw const EditFailure('FULL_ACCESS_REQUIRED');
    }
    final editor = grant.edits.editor;
    final proposal = grant.edits.status(id);
    if (proposal['operation'] != 'create_video' ||
        proposal['voice'] == null ||
        proposal['status'] != 'applied' ||
        proposal['revision'] != editor.state.revision) {
      throw const EditFailure('APPLIED_NARRATED_VIDEO_REQUIRED');
    }
    final job = _jobs[grant];
    if (job != null && job.id == id) return job._respond(action);
    if (action != ExportAction.start) {
      throw const EditFailure('EXPORT_NOT_FOUND');
    }
    if (job != null && job._active) {
      throw const EditFailure('EXPORT_BUSY');
    }
    final plan = editor.state.plan;
    if (editor.state.busy ||
        plan == null ||
        !identical(plan.project, editor.state.project)) {
      throw ReadFailure.busy;
    }
    final next = VideoExportJob._(id, plan);
    _jobs[grant] = next;
    unawaited(next._run(grant, plan));
    return next._respond(action);
  }

  bool get _active => _status == 'running' || _status == 'cancelling';

  Map<String, dynamic> _respond(ExportAction action) {
    if (action == ExportAction.result && _status != 'completed') {
      throw const EditFailure('EXPORT_NOT_READY');
    }
    if (action == ExportAction.cancel && _status == 'running' && !_committed) {
      _status = 'cancelling';
      _service.cancelled = true;
    }
    return {
      ..._details,
      'status': _status,
      'percent': _percent,
      if (action == ExportAction.start || action == ExportAction.result)
        ..._paths,
    };
  }

  Future<void> _run(EditorGrant grant, ProjectPlan plan) async {
    final editor = grant.edits.editor;
    final service = _service;
    final revision = editor.state.revision;
    void progress(double fraction) {
      if (!grant.active ||
          editor.state.revision != revision ||
          !identical(editor.state.project, plan.project)) {
        service.cancelled = true;
      }
      _percent = (fraction * 100).floor().clamp(_percent, 99);
    }

    try {
      _paths = await deliverVideo(
        service,
        plan,
        DoodleRenderer(editor.artworks),
        progress,
        onCommitted: () => _committed = true,
      );
      _status = 'completed';
      _percent = 100;
    } on ExportCancelled {
      _status = 'cancelled';
    } catch (_) {
      _status = service.cancelled ? 'cancelled' : 'failed';
    }
  }
}
