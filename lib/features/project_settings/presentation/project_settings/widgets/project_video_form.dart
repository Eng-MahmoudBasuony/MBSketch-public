import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../l10n/app_strings.dart';
import 'background_picker.dart';
import '../../../../design_system/presentation/menus/app_menu.dart';
import '../../../../design_system/presentation/layout/settings_workspace.dart';
import '../project_settings_cubit.dart';
import '../../../domain/project_settings_draft.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../../design_system/presentation/fields/app_text_field.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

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
    final matching = VideoPreset.all.indexWhere(
      (p) =>
          p.width == draft.settings.outputSize.width &&
          p.height == draft.settings.outputSize.height,
    );
    final quick = [
      BoardBackground.board,
      BoardBackground.cream,
      BoardBackground.black,
      BoardBackground.transparent,
    ];
    if (!quick.contains(draft.settings.boardBackground)) {
      quick[1] = draft.settings.boardBackground;
    }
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
                child: _FormatCard(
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
          value: matching,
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
            backgrounds: quick,
            textDirection: TextDirection.ltr,
            labels: const {
              BoardBackground.cream: 'Paper',
              BoardBackground.quietPaper: 'Paper',
            },
            tileStyle: BackgroundTileStyle.swatch,
            tileHeight: 64,
            tileWidth: ((box.maxWidth - 8 * (quick.length - 1)) / quick.length)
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

class _FormatCard extends StatelessWidget {
  const _FormatCard({
    required this.format,
    required this.selected,
    required this.onTap,
  });
  final CanvasFormat format;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: colors.surface,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            height: 110,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected ? colors.primary : colors.outlineVariant,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Stack(
              children: [
                if (selected)
                  PositionedDirectional(
                    top: 9,
                    end: 9,
                    child: Icon(
                      Icons.check_circle,
                      size: 18,
                      color: colors.primary,
                    ),
                  ),
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        height: 34,
                        width: 52,
                        child: Center(
                          child: AspectRatio(
                            aspectRatio: format.aspectRatio,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: colors.onSurface,
                                  width: 2,
                                ),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      AppText(
                        context.localizeMessage(format.label),
                        style: theme.textTheme.bodyMedium,
                      ),
                      AppText(
                        format.ratio,
                        textDirection: TextDirection.ltr,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shared field for video and audio settings; menu focus/accessibility stays
/// with the existing AppMenuField rather than a custom popup implementation.
class SettingsInlineMenu<T> extends StatelessWidget {
  const SettingsInlineMenu({
    super.key,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    this.labelWidth = 110,
  });
  final double labelWidth;
  final String label;
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T> onChanged;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(
        width: labelWidth,
        child: AppText(
          context.localizeMessage(label),
          style: Theme.of(context).textTheme.labelMedium,
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: AppMenuField<T>(
          initialValue: value,
          items: items,
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
          decoration: const InputDecoration(),
        ),
      ),
    ],
  );
}
