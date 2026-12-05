import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../l10n/app_strings.dart';
import 'background_picker.dart';
import '../../../../design_system/presentation/layout/settings_workspace.dart';
import '../project_settings_cubit.dart';
import '../../../domain/project_settings_draft.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../../design_system/presentation/fields/app_text_field.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import 'canvas_format_card.dart';
import '../../../../design_system/presentation/settings/settings_inline_menu.dart';
export '../../../../design_system/presentation/settings/settings_inline_menu.dart'
    show SettingsInlineMenu;

class ProjectVideoForm extends StatelessWidget {
  const ProjectVideoForm({
    super.key,
    required this.cubit,
    required this.draft,
    required this.title,
    required this.width,
    required this.height,
    required this.showBackgrounds,
    required this.colorControls,
  });
  final ProjectSettingsCubit cubit;
  final ProjectSettingsDraft draft;
  final TextEditingController title, width, height;
  final VoidCallback showBackgrounds;
  final Widget colorControls;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    Widget dimension(
      String label,
      TextEditingController controller,
      ValueChanged<String> change,
    ) => SettingsLabeledField(
      label: label,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: AppTextField(
          controller: controller,
          textDirection: TextDirection.ltr,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(suffixText: 'px'),
          onChanged: change,
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsLabeledField(
          label: context.l10n.projectName,
          child: AppTextField(
            key: const ValueKey('project-settings-title'),
            controller: title,
            onChanged: cubit.title,
            textDirection: RegExp(r'[\u0600-\u06FF]').hasMatch(draft.title)
                ? TextDirection.rtl
                : TextDirection.ltr,
          ),
        ),
        const SizedBox(height: 22),
        AppText(
          context.l10n.videoFormat,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final (i, format) in CanvasFormat.values.indexed) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: CanvasFormatCard(
                  format: format,
                  selected: format.matches(draft.settings),
                  onTap: () => cubit.preset(format.preset),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 20),
        SettingsInlineMenu<int>(
          label: context.l10n.size,
          labelWidth: 64,
          value: draft.matchingPresetIndex,
          items: [
            DropdownMenuItem(
              value: -1,
              child: AppText(context.l10n.customSize),
            ),
            for (final (i, p) in VideoPreset.all.indexed)
              DropdownMenuItem(
                value: i,
                child: AppText(
                  i == 0
                      ? '${context.l10n.fullHd} · ${p.width} × ${p.height}'
                      : '${context.localizeMessage(p.name)} · ${p.width} × ${p.height}',
                  textDirection: TextDirection.ltr,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (v) {
            if (v >= 0) cubit.preset(VideoPreset.all[v]);
          },
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: dimension(
                'Width',
                width,
                (v) => cubit.dimensions(width: v),
              ),
            ),
            AppIconButton(
              tooltip: context.l10n.swapDimensions,
              onPressed: cubit.swapDimensions,
              icon: const Icon(Icons.swap_horiz),
            ),
            Expanded(
              child: dimension(
                'Height',
                height,
                (v) => cubit.dimensions(height: v),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        SettingsInlineMenu<VideoRate>(
          label: context.l10n.frameRate,
          value: draft.settings.videoRate,
          items: [
            for (final rate in VideoRate.values)
              DropdownMenuItem(
                value: rate,
                child: AppText(
                  '${rate.label} fps',
                  textDirection: TextDirection.ltr,
                ),
              ),
          ],
          onChanged: (v) =>
              cubit.settings(draft.settings.copyWith(videoRate: v)),
        ),
        const SizedBox(height: 10),
        AppText(
          context.l10n.resolutionChangesKeepDrawingCoordinates,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        const Divider(height: 1),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: AppText(
                context.l10n.boardBackground,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            AppButton.text(
              onPressed: showBackgrounds,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppText(context.l10n.viewAll),
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right, size: 16),
                ],
              ),
            ),
          ],
        ),
        LayoutBuilder(
          builder: (context, box) => BackgroundPicker(
            showTitle: false,
            settings: draft.settings,
            backgrounds: draft.quickBackgrounds,
            textDirection: TextDirection.ltr,
            labels: const {
              BoardBackground.cream: 'Paper',
              BoardBackground.quietPaper: 'Paper',
            },
            tileStyle: BackgroundTileStyle.swatch,
            tileHeight: 64,
            tileWidth:
                ((box.maxWidth - 8 * (draft.quickBackgrounds.length - 1)) /
                        draft.quickBackgrounds.length)
                    .clamp(64, 132),
            onChanged: (v) =>
                cubit.settings(draft.settings.copyWith(boardBackground: v)),
          ),
        ),
        if (draft.settings.boardBackground == BoardBackground.solid) ...[
          const SizedBox(height: 8),
          colorControls,
        ],
      ],
    );
  }
}
