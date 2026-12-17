part of '../video_workspace_view.dart';

class _VideoWorkspaceHeader extends StatelessWidget {
  const _VideoWorkspaceHeader({
    required this.state,
    required this.session,
    required this.onTrackTarget,
    required this.onReviewTarget,
    required this.onLibrary,
    required this.onAudio,
  });
  final VideoDocumentState state;
  final VideoWorkspaceSession session;
  final VoidCallback? onTrackTarget, onAudio, onLibrary;
  final ValueChanged<String>? onReviewTarget;
  @override
  Widget build(BuildContext context) =>
      BlocSelector<VideoPlaybackCubit, VideoPlaybackState, bool>(
        bloc: session.media.playback,
        selector: (state) => state.phase == VideoPlaybackPhase.paused,
        builder: (context, paused) => Row(
          children: [
            Expanded(
              child: AppText(
                state.document.title,
                style: Theme.of(context).textTheme.titleLarge,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (onTrackTarget != null)
              AppIconButton(
                tooltip: context.l10n.selectTrackingTarget,
                onPressed: paused ? onTrackTarget : null,
                icon: const Icon(Icons.track_changes),
              ),

            if (onReviewTarget != null && state.document.targets.isNotEmpty)
              VideoTrackingTargetMenu(
                document: state.document,
                enabled: paused,
                onReview: onReviewTarget!,
              ),

            if (onAudio != null)
              AppIconButton(
                tooltip: context.l10n.videoAudio,
                onPressed: onAudio,
                icon: const Icon(Icons.audio_file_outlined),
              ),
            if (onLibrary != null)
              AppIconButton(
                tooltip: context.l10n.addLibraryAnnotation,
                onPressed: paused ? onLibrary : null,
                icon: const Icon(Icons.collections_outlined),
              ),

            AppIconButton(
              tooltip: context.l10n.undo,
              onPressed: state.canUndo ? session.document.undo : null,
              icon: const Icon(Icons.undo),
            ),
            AppIconButton(
              tooltip: context.l10n.redo,
              onPressed: state.canRedo ? session.document.redo : null,
              icon: const Icon(Icons.redo),
            ),
          ],
        ),
      );
}
