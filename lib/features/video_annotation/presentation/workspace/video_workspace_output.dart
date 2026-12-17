part of 'video_workspace_page.dart';

extension _WorkspaceOutput on _WorkspaceOperations {
  Future<void> portableCopy() async {
    final files = widget.files;
    final save = files?.state.save;
    final access = files?.access;
    if (copying ||
        exporting ||
        save == null ||
        access is! VideoPortableCopyAccess) {
      return;
    }
    await _run(_WorkspaceOperation.copying, () async {
      final owner = VideoPortableCopyCubit(
        access: access as VideoPortableCopyAccess,
        snapshot: save.capture(),
      );
      _portableCopyOwner = owner;
      try {
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) => VideoPortableCopyDialog(owner: owner),
        );
      } finally {
        try {
          await owner.close();
        } finally {
          _portableCopyOwner = null;
        }
      }
    });
  }

  Future<void> export(VideoWorkspaceSession session) async {
    if (exporting || widget.exporter == null || widget.exporter!.state.busy) {
      return;
    }
    await _run(_WorkspaceOperation.exporting, () async {
      final position = await session.preparePausedEdit();
      if (!mounted || !identical(widget.importer.state.workspace, session)) {
        return;
      }
      if (position == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: AppText(
              context.l10n.pauseVideoSuccessfullyBeforeExporting,
            ),
          ),
        );
        return;
      }
      await showVideoExportDialog(
        context,
        owner: widget.exporter!,
        snapshot: session.document.state.document,
      );
    });
  }
}
