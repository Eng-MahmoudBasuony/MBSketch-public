part of '../layer_move_dialog.dart';

class _LayerMoveActions extends StatelessWidget {
  const _LayerMoveActions({
    required this.draft,
    required this.state,
    required this.validPosition,
  });
  final LayerMoveCubit draft;
  final LayerMoveState state;
  final bool validPosition;
  @override
  Widget build(BuildContext context) {
    final order = state.order;
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.error != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Semantics(
              liveRegion: true,
              child: AppText(
                context.localizeMessage(state.error!),
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
          ),
        const SizedBox(height: 16),
        Row(
          textDirection: TextDirection.ltr,
          children: [
            AppButton.text(
              onPressed: () => Navigator.pop(context),
              child: AppText(context.l10n.cancel),
            ),
            const Spacer(),
            AppButton.primary(
              onPressed:
                  order == null ||
                      (state.placement == LayerPlacement.position &&
                          !validPosition)
                  ? null
                  : () {
                      if (draft.apply()) Navigator.pop(context);
                    },
              child: AppText(context.l10n.applyMove),
            ),
          ],
        ),
      ],
    );
  }
}
