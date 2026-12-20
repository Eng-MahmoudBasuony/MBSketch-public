import 'dart:async';
import 'dart:math';

import '../../../core/document/domain/project.dart';
import '../../../core/rendering/renderer.dart';
import '../../../core/rendering/timeline.dart';
import '../../editor/domain/document/editor_cubit.dart';
import '../../editor/domain/editor_context.dart';
import '../../editor/domain/prepared_document_edit.dart';
import '../../editor/domain/use_cases/commit_document_edit.dart';
import '../../editor/domain/use_cases/prepare_document_edit.dart';
import '../../editor/domain/use_cases/read_editor_context.dart';
import 'narration/narrate_storyboard.dart';
import 'narration/narration_services.dart';
import 'narration/sync_narration.dart';
import 'tracing/trace_image.dart';
import 'direction/video_production.dart';
import 'tracing/separate_artwork.dart';
import 'tracing/time_drawing.dart';
import 'preview_frame.dart';
import 'quality/video_review.dart';
import 'video_storyboard.dart';
import 'video_style.dart';
import 'brand_style.dart';
import 'drawing_style.dart';
export 'drawing_style.dart' show EditFailure;
part 'edit_candidate.dart';
part 'trace_edit.dart';
part 'scene_edits.dart';
part 'prepare_proposal.dart';
part 'commit_repair.dart';

enum EditAccess { readOnly, ask, full }

/// Holds one proposal. Only the local review UI receives a decision callback.
final class EditorEdits {
  EditorEdits(
    this.editor,
    this.access,
    this.active,
    this.onReview, [
    this.narration,
  ]);
  final NarrationServices? narration;
  final EditorCubit editor;
  final EditAccess access;
  final bool Function() active;
  final void Function(EditorEdits)? onReview;
  PreparedDocumentEdit? _pending;
  bool _preparing = false;
  Timer? _expiry;
  final _age = Stopwatch();
  static const lifetime = Duration(minutes: 5);
  Map<String, dynamic> _result = {};
  String label = '';
  EditPreview? preview;
  final _finished = StreamController<void>.broadcast();
  Stream<void> get finished => _finished.stream;

  Future<Map<String, dynamic>> request({
    required EditorContext source,
    required ProjectPlan plan,
    required String id,
    required String graphicId,
    double? seconds,
    String tool = 'set_graphic_duration',
    Map<String, dynamic> args = const {},
    required bool Function() current,
  }) async {
    _requireAvailable();
    bool valid() => current() && _current(source);
    _preparing = true;
    try {
      final candidate = await _EditCandidate.prepare(
        editor,
        source,
        plan,
        tool,
        graphicId,
        seconds,
        args,
        valid,
        narration,
      );
      if (identical(candidate.project, source.project)) {
        return {'status': 'unchanged', 'revision': source.revision};
      }
      final draft = await _prepare(source, plan, candidate, valid);
      if (!valid()) throw const EditFailure('STALE_CONTEXT');
      _stage(id, draft.edit, plan, candidate, draft.frames);
      return status(id);
    } finally {
      _preparing = false;
    }
  }

  Map<String, dynamic> status(String id) {
    if (!active() || _result['proposalId'] != id) {
      throw const EditFailure('UNKNOWN_PROPOSAL');
    }
    invalidate();
    return Map.of(_result);
  }

  ProjectPlan previewPlan(String id) {
    final plan = status(id)['status'] == 'pending' ? _pending?.plan : null;
    if (plan == null) throw const EditFailure('NO_PENDING_EDIT');
    return plan;
  }

  String get proposalId => _result['proposalId'] as String;
  void invalidate() {
    final edit = _pending;
    if (edit == null) return;
    if (_age.elapsed >= lifetime) {
      _finish('expired');
    } else if (!_current(edit.source)) {
      _finish('stale');
    }
  }

  void decide(String id, bool apply) {
    if (_result['proposalId'] != id) return;
    invalidate();
    final edit = _pending;
    if (edit == null) return;
    if (!apply) return _finish('rejected');
    final ok = CommitDocumentEdit(editor)(
      edit,
      isCurrent: () => _current(edit.source),
    );
    if (ok) _result['revision'] = editor.state.revision;
    _finish(ok ? 'applied' : 'stale');
  }

  void _finish(String status) {
    if (_pending == null) return;
    _pending = null;
    preview = null;
    _expiry?.cancel();
    _result['status'] = status;
    _finished.add(null);
  }

  void dispose() {
    _finish('stale');
    _finished.close();
  }
}
