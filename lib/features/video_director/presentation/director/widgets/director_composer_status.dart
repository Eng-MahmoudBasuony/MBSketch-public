part of '../director_dialog.dart';

class _DirectorComposerStatus extends StatelessWidget {
  const _DirectorComposerStatus(this.state, {required this.pauseFailed});
  final DirectorState state;
  final bool pauseFailed;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (state.busy) ...[
        const AppLinearProgressIndicator(),
        AppText(context.localizeMessage(state.stage)),
      ],
      if (pauseFailed)
        AppText(
          context.l10n.directorPauseFailed,
          key: const ValueKey('director-pause-error'),
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        )
      else if (state.error.isNotEmpty || state.mediaImportError.isNotEmpty)
        AppText(
          context.localizeMessage(
            state.mediaImportError.isNotEmpty
                ? state.mediaImportError
                : state.error,
          ),
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
    ],
  );
}
