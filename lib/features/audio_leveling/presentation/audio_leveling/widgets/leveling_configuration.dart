import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/fields/numeric_field.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../audio_leveling_draft_cubit.dart';
import '../../../domain/audio_leveling.dart';
import 'leveling_step_heading.dart';

/// The host reparents this whole subtree when the dialog changes layout.
/// Keep the target field's focus and editing buffer in the same subtree.
class LevelingConfiguration extends StatelessWidget {
  const LevelingConfiguration({
    super.key,
    required this.state,
    required this.cubit,
  });
  final AudioLevelingState state;
  final AudioLevelingDraftCubit cubit;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LevelingStepHeading(
          number: 2,
          title: context.l10n.chooseListeningLevel,
          detail: context.l10n.useTargetLevelMatchRecordingAlreadySoundsRight,
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<AudioLevelKey?>(
          initialValue: state.reference,
          isExpanded: true,
          decoration: InputDecoration(
            border: const OutlineInputBorder(),
            labelText: context.l10n.matchNarration,
          ),
          items: [
            DropdownMenuItem(
              value: null,
              child: AppText(context.l10n.setTargetLevel),
            ),
            for (final entry in cubit.entries)
              DropdownMenuItem(
                value: entry.key,
                child: AppText(
                  '${entry.sceneName} · ${entry.audio.clip.name}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: state.busy || cubit.stale ? null : cubit.reference,
        ),
        const SizedBox(height: 8),
        if (state.reference == null) ...[
          NumericField(
            enabled: !state.busy && !cubit.stale,
            label: context.l10n.targetLoudnessLufs,
            value: state.target,
            onChanged: cubit.target,
            onValidityChanged: cubit.validity,
            validator: (text) =>
                validNarrationTarget(double.tryParse(text ?? '') ?? double.nan)
                ? null
                : context.l10n.chooseTargetBetween3010Lufs,
          ),
          AppText(
            context
                .l10n
                .lufsMeasuresListeningLoudnessMoreNegativeValuesQuieter16StartingTarget,
          ),
        ] else
          AppText(
            context.l10n.referenceRecordingSetsLevelItOnlyChangedIfSelected,
          ),
        const SizedBox(height: 20),
        LevelingStepHeading(
          number: 3,
          title: context.l10n.listenReview,
          detail: context
              .l10n
              .afterMeasuringCompareOriginalPreparedAudioRecordingList,
        ),
        if (state.results.isNotEmpty) ...[
          const SizedBox(height: 8),
          AppText(
            context.l10n.preparedChangesKeptUnchanged(
              state.changedCount,
              state.unchangedCount,
            ),
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ],
        if (state.canApply)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: state.reviewed,
            onChanged: (value) => cubit.review(value ?? false),
            title: AppText(context.l10n.iReviewedSelectedAudioLevels),
          ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: AppText(context.l10n.whatChangesWhatStays),
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppText(
                    context
                        .l10n
                        .onlySelectedNarrationLeveledMusicPencilAudioTimingTrimsPreserved,
                  ),
                  const SizedBox(height: 8),
                  AppText(
                    context
                        .l10n
                        .originalRecordingsPreservedLosslessPreparedAudioIncreasesProjectSizeClipsWithin0,
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
