import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../audio_leveling_draft_cubit.dart';
import 'audio_leveling_instruction.dart';

class LevelingActions extends StatelessWidget {
  const LevelingActions({super.key, required this.state, required this.cubit});
  final AudioLevelingState state;
  final AudioLevelingDraftCubit cubit;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final nextStep = audioLevelingInstruction(context, state);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Divider(height: 24),
        if (state.busy) ...[
          AppLinearProgressIndicator(
            value: state.progress == 0 ? null : state.progress,
          ),
          const SizedBox(height: 8),
        ],
        Semantics(
          liveRegion: true,
          child: AppText(
            nextStep,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: state.error != null
                  ? colors.error
                  : colors.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          runSpacing: 8,
          children: [
            AppButton.text(
              onPressed: () => Navigator.pop(context),
              child: AppText(context.l10n.cancel),
            ),
            if (state.busy)
              AppButton.secondary(
                onPressed: cubit.cancel,
                child: AppText(context.l10n.cancelAnalysis),
              )
            else
              AppButton.primaryIcon(
                style: state.canApply
                    ? FilledButton.styleFrom(
                        backgroundColor: colors.secondaryContainer,
                        foregroundColor: colors.onSecondaryContainer,
                      )
                    : null,
                onPressed:
                    state.selected.isEmpty || !state.inputValid || cubit.stale
                    ? null
                    : cubit.analyze,
                icon: const Icon(Icons.equalizer),
                label: AppText(context.l10n.measurePrepareLoudness),
              ),
            AppButton.primary(
              onPressed: state.readyToApply
                  ? () {
                      if (cubit.applyReviewed()) Navigator.pop(context);
                    }
                  : null,
              child: AppText(context.l10n.apply),
            ),
          ],
        ),
      ],
    );
  }
}
