part of 'video_workspace_page.dart';

extension _WorkspaceEdits on _WorkspaceOperations {
  Future<bool> _prepareEdit(VideoWorkspaceSession session) async {
    final clock = await session.preparePausedEdit();
    return mounted &&
        clock != null &&
        identical(widget.importer.state.workspace, session);
  }

  Future<void> drawingSettings(VideoWorkspaceSession session) async {
    if (_operationActive) return;
    await _run(_WorkspaceOperation.editingDrawing, () async {
      if (!await _prepareEdit(session) || !mounted) return;
      await showVideoDrawingSettingsDialog(
        context,
        session.document,
        importCustomHand: widget.importCustomHand,
      );
    });
  }

  Future<void> library(VideoWorkspaceSession session) async {
    if (insertingLibrary || tracking || editingAudio || exporting) return;
    await _run(_WorkspaceOperation.insertingLibrary, () async {
      if (!await _prepareEdit(session) || !mounted) return;
      await widget.openLibrary!(context, session);
    });
  }

  Future<void> audio(VideoWorkspaceSession session) async {
    if (editingAudio) return;
    await _run(_WorkspaceOperation.editingAudio, () async {
      final insertionTime = await session.prepareAudioEdit();
      if (!mounted) return;
      if (!identical(widget.importer.state.workspace, session)) return;
      if (insertionTime == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: AppText(
              context.l10n.pauseVideoSuccessfullyBeforeEditingAudio,
            ),
          ),
        );
        return;
      }
      await showVideoAudioDialog(
        context,
        owner: session.document,
        reader: widget.audioReader!,
        pickAudio: widget.pickAudio!,
        insertionTime: insertionTime,
      );
    });
  }

  Future<void> track(VideoWorkspaceSession session, {String? targetId}) async {
    if (tracking) return;
    await _run(_WorkspaceOperation.tracking, () async {
      try {
        final VideoTrackingReview review;
        if (targetId != null) {
          final factory = widget.createExistingReview;
          if (factory == null) return;
          review = factory(session.document, targetId);
        } else {
          final draft = await showVideoTargetSelectionDialog(
            context,
            session: session,
          );
          if (draft == null || !mounted) return;
          review = widget.createReview(session.document, draft);
        }
        await showVideoTrackingReviewDialog(
          context,
          session: session,
          review: review,
        );
      } on StateError {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: AppText(
                context.l10n.targetVideoChangedReopenTrackingReview,
              ),
            ),
          );
        }
      }
    });
  }
}
