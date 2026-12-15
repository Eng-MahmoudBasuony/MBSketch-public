import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/fields/app_text_field.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../domain/sessions/reference_cubit.dart';
import 'reference_style_picker.dart';

class ReferenceScriptSection extends StatelessWidget {
  const ReferenceScriptSection({
    super.key,
    required this.cubit,
    required this.state,
    required this.script,
    required this.onClear,
    required this.onUndo,
  });
  final ReferenceCubit cubit;
  final ReferenceState state;
  final TextEditingController script;
  final VoidCallback onClear, onUndo;
  @override
  Widget build(BuildContext context) {
    final doc = state.document;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppText(
          context
              .l10n
              .useChatGptConnectionChooseVisualReferenceOnceThenReviewEachGenerated,
        ),
        ReferenceStylePicker(state: state, cubit: cubit),
        const SizedBox(height: 12),
        AppTextField(
          controller: script,
          minLines: 3,
          maxLines: 7,
          maxLength: 24000,
          enabled: !state.busy,
          decoration: InputDecoration(
            labelText: context.l10n.videoScript,
            border: const OutlineInputBorder(),
          ),
        ),
        if (cubit.technical != null)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: doc.technicalStyle,
            onChanged: state.busy || doc.profile != null
                ? null
                : (enabled) => cubit.setTechnicalStyle(enabled == true),
            title: AppText(context.l10n.useTechnicalTeachingStylesNewScenes),
            subtitle: AppText(
              (doc.profile != null
                  ? context
                        .l10n
                        .aiReferenceProfilesUseImageArtworkChooseSingleReferenceEnableTechnicalTeaching
                  : context
                        .l10n
                        .configurationFilesDartCodeDeviceScreensDiagnosticsUseEditableTextExistingApproved),
            ),
          ),
        Wrap(
          spacing: 8,
          children: [
            AppButton.textIcon(
              onPressed: !state.loaded ? null : onClear,
              icon: const Icon(Icons.clear_all),
              label: AppText(context.l10n.clearPrompt),
            ),
            if (cubit.canUndoClear)
              AppButton.textIcon(
                onPressed: onUndo,
                icon: const Icon(Icons.undo),
                label: AppText(context.l10n.undoClear),
              ),
          ],
        ),
        AppText(
          context
              .l10n
              .clearsPromptUnapprovedScenesKeepsReferenceApprovedArtwork,
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}
