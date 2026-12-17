import 'dart:async';
import 'dart:math';

import '../../../core/rendering/renderer.dart';
import '../../../core/rendering/timeline.dart';
import '../../editor/domain/document/editor_cubit.dart';
import '../../editor/domain/editor_context.dart';
import '../../editor/domain/prepared_document_edit.dart';
import '../../editor/domain/use_cases/commit_document_edit.dart';
import '../../editor/domain/use_cases/prepare_document_edit.dart';
import '../../editor/domain/use_cases/read_editor_context.dart';
import 'preview_frame.dart';
import 'drawing_style.dart';
export 'drawing_style.dart' show EditFailure;

enum EditAccess { readOnly, ask, full }

typedef EditPreview = ({
  double seconds,
  PreviewFrame before,
  PreviewFrame after,
});

/// Holds one proposal. Only the local review UI receives a decision callback.
final class EditorEdits {
  EditorEdits(this.editor, this.access, this.active, this.onReview);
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

  bool _current(EditorContext source) =>
      active() &&
      !editor.state.busy &&
      ReadEditorContext(editor)
          .isCurrent(source, scope: DocumentEditScope.selection);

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
    if (access == EditAccess.readOnly || !active()) {
      throw const EditFailure('READ_ONLY');
    }
    if (_preparing || _pending != null) throw const EditFailure('REVIEW_BUSY');
    if (tool == 'set_graphic_duration' &&
        (seconds == null ||
            !seconds.isFinite ||
            seconds < .05 ||
            seconds > 60)) {
      throw const EditFailure('INVALID_DURATION');
    }
    final index = editor.state.sceneIndex;
    final scene = source.project.scenes[index];
    final graphics = [...scene.graphics];
    final matches = graphics.indexed
        .where((e) => e.$2.id == graphicId)
        .toList();
    if (matches.length != 1 ||
        (source.selection.isNotEmpty &&
            (source.selection.length != 1 ||
                !source.selection.contains(graphicId)))) {
      throw const EditFailure('INVALID_TARGET');
    }
    final (i, graphic) = matches.single;
    if (graphic.locked ||
        !graphic.visible ||
        graphic.groupId != null ||
        graphic.isGeneratedSpeechEmphasis) {
      throw const EditFailure('PROTECTED_LAYER');
    }
    final segment = plan.segments[index];
    final layer =
        segment.plan.graphics[graphics.take(i).where((g) => g.visible).length];
    final change = tool == 'set_graphic_duration'
        ? null
        : DrawingStyle(layer, source.project.settings).change(tool, args);
    if (change == null
        ? graphic.duration == seconds
        : identical(change.graphic, graphic) &&
              identical(change.settings, source.project.settings)) {
      return {'status': 'unchanged', 'revision': source.revision};
    }
    bool valid() => current() && _current(source);
    _preparing = true;
    try {
      graphics[i] = change?.graphic ?? graphic.copyWith(duration: seconds);
      final scenes = [...source.project.scenes]
        ..[index] = scene.copyWith(graphics: graphics);
      final edit = await PrepareDocumentEdit(editor)(
        source: source,
        candidate: source.project.copyWith(
          scenes: tool == "set_hand_style" ? null : scenes,
          settings: change?.settings,
        ),
        isCurrent: valid,
      );
      if (edit == null || !valid()) throw const EditFailure('STALE_CONTEXT');
      final next = edit.plan!;
      if (access == EditAccess.ask) {
        if (onReview == null) throw const EditFailure('REVIEW_UNAVAILABLE');
        final time = min(
          min(plan.duration, next.duration),
          segment.contentStart +
              layer.start +
              layer.duration * (change == null ? 0.75 : 0.48),
        );
        final renderer = DoodleRenderer(editor.artworks);
        final before = await previewFrame(renderer, plan, time, 400);
        if (!valid()) throw const EditFailure('STALE_CONTEXT');
        final after = await previewFrame(renderer, next, time, 400);
        if (!valid()) throw const EditFailure('STALE_CONTEXT');
        preview = (seconds: time, before: before, after: after);
      }
      _result = {
        'proposalId': id,
        'status': 'pending',
        'graphicId': graphicId,
        'sceneNumber': index + 1,
        'beforeSeconds': graphic.duration,
        'afterSeconds': graphics[i].duration,
        ...?change?.details,
        'projectBeforeSeconds': plan.duration,
        'projectAfterSeconds': next.duration,
        'revision': source.revision,
      };
      label = String.fromCharCodes(graphic.name.runes.take(100));
      _pending = edit;
      _age
        ..reset()
        ..start();
      if (access == EditAccess.full) {
        decide(id, true);
      } else {
        _expiry = Timer(lifetime, () => _finish('expired'));
        try {
          onReview!(this);
        } catch (_) {
          _finish('rejected');
          rethrow;
        }
      }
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
    if (status(id)['status'] != 'pending' || _pending == null) {
      throw const EditFailure('NO_PENDING_EDIT');
    }
    return _pending!.plan!;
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
