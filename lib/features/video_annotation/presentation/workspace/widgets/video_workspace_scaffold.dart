part of '../video_workspace_page.dart';

class _VideoWorkspaceScaffold extends StatelessWidget {
  const _VideoWorkspaceScaffold({
    required this.importer,
    required this.files,
    required this.onDrawing,
    required this.onCopy,
    required this.showExport,
    required this.onExport,
    required this.onTrack,
    required this.onReview,
    required this.onAudio,
    required this.onLibrary,
  });
  final VideoWorkspaceImportCubit importer;
  final VideoWorkspaceFiles? files;
  final bool showExport;
  final VoidCallback? onCopy;
  final ValueChanged<VideoWorkspaceSession>? onDrawing,
      onExport,
      onTrack,
      onAudio,
      onLibrary;
  final void Function(VideoWorkspaceSession, String)? onReview;
  // One second is the editable initial span for a newly drawn annotation. The
  // source duration is still authoritative; short-source conflicts stay explicit.
  static const initialDrawDuration = Duration(seconds: 1);
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: AppText(context.l10n.videoAnnotation),
      actions: [
        _VideoSessionAction(
          importer: importer,
          tooltip: context.l10n.drawingHand,
          icon: Icons.draw_outlined,
          onPressed: onDrawing,
        ),
        if (files != null) VideoFileActions(files: files!),
        if (files?.access is VideoPortableCopyAccess)
          BlocBuilder<VideoWorkspaceFiles, VideoWorkspaceFilesState>(
            bloc: files!,
            builder: (context, state) => AppIconButton(
              tooltip: context.l10n.savePortableCopy,
              onPressed: state.save == null || state.choosing ? null : onCopy,
              icon: const Icon(Icons.folder_copy_outlined),
            ),
          ),
        if (showExport)
          _VideoSessionAction(
            importer: importer,
            tooltip: context.l10n.exportMp4,
            icon: Icons.file_download_outlined,
            onPressed: onExport,
          ),
      ],
    ),
    body: BlocBuilder<VideoWorkspaceImportCubit, VideoWorkspaceImportState>(
      bloc: importer,
      builder: (context, state) {
        final workspace = state.workspace;
        if (state.phase == VideoWorkspaceImportPhase.ready &&
            workspace != null) {
          return Padding(
            padding: const EdgeInsets.all(12),
            child: VideoWorkspaceView(
              session: workspace,
              drawDuration: initialDrawDuration,
              annotationName: context.l10n.videoAnnotation,
              onTrackTarget: onTrack == null ? null : () => onTrack!(workspace),
              onReviewTarget: onReview == null
                  ? null
                  : (id) => onReview!(workspace, id),
              onAudio: onAudio == null ? null : () => onAudio!(workspace),
              onLibrary: onLibrary == null ? null : () => onLibrary!(workspace),
            ),
          );
        }
        return VideoImportPanel(
          state: state,
          files: files,
          onImport: files?.importVideo ?? importer.choose,
        );
      },
    ),
  );
}
