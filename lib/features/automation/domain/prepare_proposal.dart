part of 'editor_edits.dart';

typedef EditPreview = ({
  double seconds,
  PreviewFrame before,
  PreviewFrame after,
  List<PreviewFrame> scenes,
});

extension _PrepareProposal on EditorEdits {
  void _requireAvailable() {
    if (access == EditAccess.readOnly || !active()) {
      throw const EditFailure('READ_ONLY');
    }
    if (_preparing || _pending != null) throw const EditFailure('REVIEW_BUSY');
  }

  bool _current(EditorContext source) =>
      active() &&
      !editor.state.busy &&
      ReadEditorContext(editor)
          .isCurrent(source, scope: DocumentEditScope.selection);

  Future<({PreparedDocumentEdit edit, EditPreview? frames})> _prepare(
    EditorContext source,
    ProjectPlan plan,
    _EditCandidate candidate,
    bool Function() valid,
  ) async {
    if (!valid()) throw const EditFailure('STALE_CONTEXT');
    final edit = await PrepareDocumentEdit(editor)(
      source: source,
      candidate: candidate.project,
      isCurrent: valid,
    );
    if (edit == null || !valid()) throw const EditFailure('STALE_CONTEXT');
    final next = edit.plan!;
    if (candidate.details['operation'] == 'trace_image') {
      final ids =
          candidate.details['partIds'] ?? [candidate.details['graphicId']];
      final layers = next.segments[editor.state.sceneIndex].plan.graphics.where(
        (l) => ids.contains(l.graphic.id),
      );
      if (layers.length != ids.length ||
          layers.fold<int>(0, (n, l) => n + l.artwork.penStrokes.length) !=
              candidate.details['strokeCount'] ||
          layers.any((l) => !DrawingStyle(l, next.project.settings).canStyle)) {
        throw const EditFailure('INVALID_TRACE_GEOMETRY');
      }
    }
    if (candidate.details['operation'] == 'create_video') {
      candidate.details['qualityReview'] = await reviewVideo(next, valid);
    }
    EditPreview? frames;
    if (access == EditAccess.ask) {
      if (onReview == null) throw const EditFailure('REVIEW_UNAVAILABLE');
      final time = min(next.duration, candidate.time);

      final renderer = DoodleRenderer(editor.artworks);
      final before = await previewFrame(
        renderer,
        plan,
        min(time, plan.duration),
        400,
      );
      if (!valid()) throw const EditFailure('STALE_CONTEXT');
      final after = await previewFrame(renderer, next, time, 400);
      if (!valid()) throw const EditFailure('STALE_CONTEXT');
      final scenes = <PreviewFrame>[];
      if (candidate.details['operation'] == 'create_video') {
        scenes.add(after);
        for (final segment in next.segments.skip(1)) {
          final end = segment.end - segment.plan.scene.holdDuration;
          scenes.add(await previewFrame(renderer, next, end - 0.000001, 400));
          if (!valid()) throw const EditFailure('STALE_CONTEXT');
        }
      }
      frames = (
        seconds: time,
        before: before,
        after: after,
        scenes: List<PreviewFrame>.unmodifiable(scenes),
      );
    }
    return (edit: edit, frames: frames);
  }

  void _stage(
    String id,
    PreparedDocumentEdit edit,
    ProjectPlan plan,
    _EditCandidate candidate,
    EditPreview? frames,
  ) {
    preview = frames;
    _pending = edit;
    _result = {
      'proposalId': id,
      'status': 'pending',
      ...candidate.details,
      'projectBeforeSeconds': plan.duration,
      'projectAfterSeconds': edit.plan!.duration,
      'revision': edit.source.revision,
    };
    label = candidate.label;
    _age
      ..reset()
      ..start();
    if (access == EditAccess.full) {
      decide(id, true);
    } else {
      _expiry = Timer(EditorEdits.lifetime, () => _finish('expired'));
      try {
        onReview!(this);
      } catch (_) {
        _finish('rejected');
        rethrow;
      }
    }
  }
}
