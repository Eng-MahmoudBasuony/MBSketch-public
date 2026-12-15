import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../../design_system/presentation/fields/app_text_field.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../domain/sessions/scene_sync_cubit.dart';

/// Build direct list children so each input keeps its own scroll position and key.
List<Widget> sceneSyncInputs(
  BuildContext context, {
  required SceneSyncState state,
  required SceneSyncCubit cubit,
  required TextEditingController script,
  required VoidCallback addAudio,
  required VoidCallback readScript,
  required ValueChanged<SceneAudioClip> editAudio,
}) => [
  AppText.title(cubit.sourceScene.name),
  const SizedBox(height: 8),
  AppText(
    context
        .l10n
        .narrationAnalyzedLocallySceneArtworkTextSentExistingScriptStudioConnectionSemantic,
  ),
  const SizedBox(height: 8),
  Row(
    children: [
      Expanded(
        child: AppButton.secondaryIcon(
          onPressed: state.interactionsBlocked ? null : addAudio,
          icon: const Icon(Icons.audio_file_outlined),
          label: AppText(context.l10n.addNarration),
        ),
      ),
      const SizedBox(width: 8),
      AppIconButton(
        onPressed: state.interactionsBlocked ? null : readScript,
        tooltip: context.l10n.importScript,
        icon: const Icon(Icons.description_outlined),
      ),
    ],
  ),
  for (final clip in state.clips)
    ListTile(
      dense: true,
      title: AppText(clip.clip.name),
      subtitle: AppText(
        context.l10n.secondsAbbreviationValue(clip.duration.toStringAsFixed(2)),
      ),
      onTap: state.interactionsBlocked ? null : () => editAudio(clip),
      trailing: AppIconButton(
        tooltip: context.l10n.remove,
        onPressed: state.interactionsBlocked
            ? null
            : () => cubit.removeAudio(clip.id),
        icon: const Icon(Icons.remove_circle_outline),
      ),
    ),
  AppTextField(
    controller: script,
    minLines: 3,
    maxLines: 6,
    maxLength: 16000,
    decoration: InputDecoration(
      labelText: context.l10n.narrationScriptOptional,
      helperText: context.l10n.recordingTimingAuthority,
    ),
    onChanged: (value) => cubit.setInput(script: value),
  ),
  DropdownButtonFormField<String>(
    initialValue: state.language,
    decoration: InputDecoration(labelText: context.l10n.speechLanguage),
    items: [
      for (final value in ['auto', 'ar', 'en'])
        DropdownMenuItem(
          value: value,
          child: AppText(switch (value) {
            'ar' => context.l10n.arabicLanguage,
            'en' => context.l10n.englishLanguage,
            _ => context.l10n.detectAutomatically,
          }),
        ),
    ],
    onChanged: (v) {
      if (v != null) cubit.setInput(language: v);
    },
  ),
  CheckboxListTile(
    contentPadding: EdgeInsets.zero,
    value: state.semanticOrder,
    onChanged: state.interactionsBlocked
        ? null
        : (v) => cubit.setPolicy(semanticOrder: v),
    title: AppText(context.l10n.allowReviewedSemanticDrawingOrder),
    subtitle: AppText(
      context
          .l10n
          .drawingOrderAlsoChangesLayerCompositingReviewOverlappingArtwork,
    ),
  ),
  CheckboxListTile(
    contentPadding: EdgeInsets.zero,
    value: state.preserveExisting,
    onChanged: state.interactionsBlocked
        ? null
        : (v) => cubit.setPolicy(preserveExisting: v),
    title: AppText(context.l10n.pinAllExistingElementTimings),
  ),
  if (!state.modelReady)
    AppButton.secondaryIcon(
      onPressed: state.interactionsBlocked ? null : cubit.downloadModel,
      icon: const Icon(Icons.download),
      label: AppText(context.l10n.downloadLocalSpeechModel547Mb),
    ),
  AppButton.primaryIcon(
    onPressed: state.interactionsBlocked || !state.modelReady
        ? null
        : cubit.analyze,
    icon: const Icon(Icons.auto_awesome),
    label: AppText(context.l10n.analyzeSynchronize),
  ),
  if (state.busy)
    AppButton.text(
      onPressed: cubit.cancel,
      child: AppText(context.l10n.cancelAnalysis),
    ),
];
