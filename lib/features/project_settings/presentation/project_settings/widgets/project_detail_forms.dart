import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/settings/settings_widgets.dart';
import '../../../../hand_settings/presentation/hand_picker/widgets/hand_selection_card.dart';
import 'brand_controls.dart';
import '../../../../design_system/presentation/fields/numeric_field.dart';
import '../project_settings_cubit.dart';
import '../../../../design_system/presentation/settings/settings_inline_menu.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/fields/app_text_field.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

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

class ProjectEditingForm extends StatelessWidget {
  const ProjectEditingForm({
    super.key,
    required this.cubit,
    required this.timecode,
    required this.onMusic,
  });
  final ProjectSettingsCubit cubit;
  final TextEditingController timecode;
  final VoidCallback onMusic;
  @override
  Widget build(BuildContext context) {
    final settings = cubit.state.settings;
    Widget note(String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: AppText.caption(context.localizeMessage(text)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsInlineMenu<MovCodec>(
          label: context.l10n.movCodec,
          value: settings.movCodec,
          items: [
            for (final value in MovCodec.values)
              DropdownMenuItem(
                value: value,
                child: AppText(value.label, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (v) => cubit.settings(settings.copyWith(movCodec: v)),
        ),
        note(
          'MOV: Rec.709 SDR · MP4: H.264. ProRes does not add HDR or source bit depth.',
        ),
        if (settings.isTransparent && !settings.movCodec.supportsAlpha)
          AppText(
            context.l10n.chooseProRes44444444XqTransparency,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        const SizedBox(height: 12),
        SettingsInlineMenu<int>(
          label: context.l10n.audioChannels,
          value: settings.audioChannels,
          items: [
            DropdownMenuItem(value: 1, child: AppText(context.l10n.mono)),
            DropdownMenuItem(value: 2, child: AppText(context.l10n.stereo)),
          ],
          onChanged: (v) => cubit.settings(settings.copyWith(audioChannels: v)),
        ),
        const SizedBox(height: 16),
        SettingsInlineMenu<int>(
          label: context.l10n.audioSampleRate,
          value: settings.audioSampleRate,
          items: const [
            DropdownMenuItem(value: 44100, child: AppText('44.1 kHz')),
            DropdownMenuItem(value: 48000, child: AppText('48 kHz')),
            DropdownMenuItem(value: 96000, child: AppText('96 kHz · MOV')),
          ],
          onChanged: (v) =>
              cubit.settings(settings.copyWith(audioSampleRate: v)),
        ),
        const SizedBox(height: 16),
        AppTextField(
          controller: timecode,
          textDirection: TextDirection.ltr,
          decoration: InputDecoration(
            labelText: context.l10n.startingTimecodeNdfMov,
            hintText: '00:00:00:00',
          ),
          onChanged: cubit.timecode,
        ),
        note(
          'Progressive, square pixels. Interlaced, anamorphic, HDR, 360° and stereoscopic projects are not supported.',
        ),
        const SettingsSection('Transitions and audio'),
        SettingsInlineMenu<Transition>(
          label: context.l10n.sceneTransition,
          value: settings.transition,
          items: [
            for (final (i, label) in ['None', 'Crossfade', 'Wipe'].indexed)
              DropdownMenuItem(
                value: Transition.values[i],
                child: AppText(context.localizeMessage(label)),
              ),
          ],
          onChanged: (v) => cubit.settings(settings.copyWith(transition: v)),
        ),
        const SizedBox(height: 16),
        NumericField(
          label: context.l10n.transitionDurationS,
          value: settings.transitionDuration,
          onChanged: (v) => cubit.settings(
            cubit.state.settings.copyWith(
              transitionDuration: v < .05 ? .05 : v,
            ),
          ),
        ),
        const SizedBox(height: 20),
        AppButton.secondaryIcon(
          onPressed: onMusic,
          icon: const Icon(Icons.music_note_outlined),
          label: AppText(
            cubit.state.music?.name ?? context.l10n.backgroundMusicHeading,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class ProjectBrandForm extends StatelessWidget {
  const ProjectBrandForm({super.key, required this.cubit});
  final ProjectSettingsCubit cubit;
  @override
  Widget build(BuildContext context) =>
      BrandControls(settings: cubit.state.settings, onChanged: cubit.settings);
}
