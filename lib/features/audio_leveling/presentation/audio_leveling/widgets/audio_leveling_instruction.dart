import 'package:flutter/widgets.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../application/audio_leveling_draft_cubit.dart';

/// Localizes the draft's already-decided next action; no eligibility policy or
/// document work belongs in the presentation mapping.
String audioLevelingInstruction(
  BuildContext context,
  AudioLevelingState state,
) => switch (state.step) {
  AudioLevelingStep.preparing =>
    context.l10n.preparingAudioYouCanCancelWithoutChangingProject,
  AudioLevelingStep.error => context.localizeMessage(state.error!),
  AudioLevelingStep.selectRecordings =>
    context.l10n.selectAtLeastOneRecordingContinue,
  AudioLevelingStep.invalidTarget => context.l10n.chooseTargetBetween3010Lufs,
  AudioLevelingStep.measure =>
    context.l10n.measureSelectedRecordingsPreviewChanges,
  AudioLevelingStep.review =>
    context.l10n.listenComparisonThenConfirmReviewApply,
  AudioLevelingStep.ready => context.l10n.readyApplyYouCanUndoAllChangesOneStep,
};
