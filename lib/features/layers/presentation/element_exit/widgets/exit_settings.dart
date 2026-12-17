part of '../element_exit_dialog.dart';

class _ExitSettings extends StatelessWidget {
  const _ExitSettings({
    required this.state,
    required this.draft,
    required this.edit,
  });
  final ElementExitDraftState state;
  final ElementExitCubit draft;
  final ValueChanged<VoidCallback> edit;
  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<bool>(
          initialValue: state.enabled,
          decoration: InputDecoration(labelText: context.l10n.elementBehavior),
          items: [
            DropdownMenuItem(
              value: false,
              child: AppText(context.l10n.keepVisible),
            ),
            DropdownMenuItem(
              value: true,
              child: AppText(context.l10n.disappearAfterDrawing),
            ),
          ],
          onChanged: (v) {
            if (v != null) edit(() => draft.update(enabled: v));
          },
        ),
        if (state.enabled) ...[
          const SizedBox(height: 12),
          NumericField(
            label: context.l10n.keepVisibleAfterDrawingS,
            value: state.hold,
            validator: (v) => ElementExitSettings.validHoldText(v)
                ? null
                : context.l10n.enterFiniteNumber,
            onValidityChanged: (v) => draft.update(holdInputValid: v),
            onChanged: (v) => edit(() => draft.update(hold: v)),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<ExitMotion>(
            initialValue: state.motion,
            decoration: InputDecoration(labelText: context.l10n.exitAnimation),
            items: [
              for (final v in ExitMotion.values)
                DropdownMenuItem(
                  value: v,
                  child: AppText(switch (v) {
                    ExitMotion.fade => context.l10n.fadeOut,
                    ExitMotion.shrink => context.l10n.shrinkOut,
                    ExitMotion.slide => context.l10n.slideOut,
                  }),
                ),
            ],
            onChanged: (v) {
              if (v != null) edit(() => draft.update(motion: v));
            },
          ),
          const SizedBox(height: 12),
          if (state.motion == ExitMotion.slide)
            DropdownButtonFormField<ExitDirection>(
              initialValue: state.direction,
              decoration: InputDecoration(
                labelText: context.l10n.exitDirection,
              ),
              items: [
                for (final v in ExitDirection.values)
                  DropdownMenuItem(
                    value: v,
                    child: AppText(switch (v) {
                      ExitDirection.left => context.l10n.left,
                      ExitDirection.right => context.l10n.right,
                      ExitDirection.up => context.l10n.up,
                      ExitDirection.down => context.l10n.down,
                    }),
                  ),
              ],
              onChanged: (v) {
                if (v != null) edit(() => draft.update(direction: v));
              },
            ),
          if (state.motion == ExitMotion.slide) const SizedBox(height: 12),
          NumericField(
            label: context.l10n.exitDurationS,
            value: state.duration,
            validator: (v) => ElementExitSettings.validDurationText(v)
                ? null
                : context.l10n.enterFiniteNumber,
            onValidityChanged: (v) => draft.update(durationInputValid: v),
            onChanged: (v) => edit(() => draft.update(duration: v)),
          ),
          AppText(
            context
                .l10n
                .exitStartsAfterDrawingCompletesChosenHoldSceneAudioTimingStayUnchanged,
          ),
          if (!state.valid)
            AppText(
              context.l10n.holdMust03600SecondsExitDurationMust010Seconds,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
        if (draft.exceedsScene)
          AppText(
            context
                .l10n
                .exitExceedsSceneEndIncreaseSceneHoldShortenBehaviorSeeFullExit,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    );
  }
}
