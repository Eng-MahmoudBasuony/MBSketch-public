part of '../video_workspace_page.dart';

/// The action follows the ready session, without rebuilding for unrelated import updates.
class _VideoSessionAction extends StatelessWidget {
  const _VideoSessionAction({
    required this.importer,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });
  final VideoWorkspaceImportCubit importer;
  final String tooltip;
  final IconData icon;
  final ValueChanged<VideoWorkspaceSession>? onPressed;
  @override
  Widget build(BuildContext context) =>
      BlocSelector<
        VideoWorkspaceImportCubit,
        VideoWorkspaceImportState,
        VideoWorkspaceSession?
      >(
        bloc: importer,
        selector: (state) => state.phase == VideoWorkspaceImportPhase.ready
            ? state.workspace
            : null,
        builder: (context, session) => AppIconButton(
          tooltip: tooltip,
          onPressed: session == null || onPressed == null
              ? null
              : () => onPressed!(session),
          icon: Icon(icon),
        ),
      );
}
