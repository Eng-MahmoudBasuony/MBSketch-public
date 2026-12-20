import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/settings/settings_inline_menu.dart';
import '../../../../design_system/presentation/settings/settings_widgets.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../../hand_settings/presentation/hand_picker/widgets/hand_alignment_dialog.dart';
import '../../../../hand_settings/presentation/hand_picker/widgets/hand_selection_card.dart';
import '../project_settings_cubit.dart';
import 'pen_ink_controls.dart';

class ProjectDrawingForm extends StatelessWidget {
  const ProjectDrawingForm({
    super.key,
    required this.cubit,
    required this.onPickHand,
    required this.onPickCustomHand,
    required this.inkColors,
  });
  final ProjectSettingsCubit cubit;
  final VoidCallback onPickHand, onPickCustomHand;
  final Widget inkColors;
  @override
  Widget build(BuildContext context) {
    final settings = cubit.state.settings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsInlineMenu<Entrance>(
          label: context.l10n.entranceStyle,
          value: settings.entrance,
          items: [
            for (final (i, label) in [
              'Hand Drawn',
              'Fade In',
              'Pop In',
            ].indexed)
              DropdownMenuItem(
                value: Entrance.values[i],
                child: AppText(context.localizeMessage(label)),
              ),
          ],
          onChanged: (v) => cubit.settings(settings.copyWith(entrance: v)),
        ),
        const SizedBox(height: 16),
        if (settings.entrance == Entrance.handDrawn) ...[
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: AppText(context.l10n.retainPressureInk),
            subtitle: AppText(context.l10n.retainPressureInkHint),
            value: settings.retainPressureInk,
            onChanged: (value) =>
                cubit.settings(settings.copyWith(retainPressureInk: value)),
          ),
          if (settings.retainPressureInk)
            PenInkControls(
              ink: settings.penInk,
              onChanged: (ink) =>
                  cubit.settings(settings.copyWith(penInk: ink)),
            ),
        ],
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: AppText(context.l10n.animateReferenceImages),
          subtitle: AppText(
            context.l10n.offShowEachImageImmediatelyOnUseSelectedEntranceStyle,
          ),
          value: settings.revealRasterImages,
          onChanged: (v) =>
              cubit.settings(settings.copyWith(revealRasterImages: v)),
        ),
        HandSelectionCard(
          hand: settings.hand,
          customHand: settings.customHand,
          onTap: onPickHand,
        ),
        if (settings.hand == 5)
          AppButton.text(
            onPressed: onPickCustomHand,
            child: AppText(
              settings.customHand == null
                  ? context.l10n.choosePngHand
                  : context.l10n.changePngHand,
            ),
          ),
        if (settings.hand == 5 && settings.customHand != null)
          AppButton.secondaryIcon(
            icon: const Icon(Icons.my_location),
            label: AppText(context.l10n.adjustImportedHand),
            onPressed: () async {
              final placement = await showHandAlignment(
                context,
                settings.customHand!,
                settings.customHandPlacement,
              );
              if (placement != null &&
                  !cubit.isClosed &&
                  cubit.state.settings.customHand == settings.customHand) {
                cubit.settings(
                  cubit.state.settings.copyWith(customHandPlacement: placement),
                );
              }
            },
          ),
        const SizedBox(height: 16),
        StrokeWidthField(
          value: settings.strokeWidth,
          onChanged: (v) => cubit.settings(settings.copyWith(strokeWidth: v)),
        ),
        const SizedBox(height: 16),
        inkColors,
      ],
    );
  }
}
