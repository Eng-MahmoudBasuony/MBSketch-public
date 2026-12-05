import 'package:mbsketch/l10n/app_strings.dart';
import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../design_system/presentation/menus/app_menu.dart';
import '../../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../../design_system/presentation/fields/app_text_field.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

class VideoSettingsPanel extends StatelessWidget {
  const VideoSettingsPanel({
    super.key,
    required this.settings,
    required this.onChanged,
    required this.width,
    required this.height,
    required this.timecode,
  });
  final ProjectSettings settings;
  final ValueChanged<ProjectSettings> onChanged;
  final TextEditingController width, height, timecode;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    Widget menu<T>(
      String label,
      T value,
      List<(T, String)> items,
      ValueChanged<T> change,
    ) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: AppMenuField<T>(
        initialValue: value,
        decoration: InputDecoration(labelText: label),
        items: [
          for (final item in items)
            DropdownMenuItem(
              value: item.$1,
              child: AppText(
                item.$2,
                textDirection: RegExp(r'[\u0600-\u06FF]').hasMatch(item.$2)
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: (v) {
          if (v != null) change(v);
        },
      ),
    );
    void dimensions() {
      final w = int.tryParse(width.text), h = int.tryParse(height.text);
      if (validVideoDimensions(w, h)) {
        onChanged(settings.copyWith(videoWidth: w, videoHeight: h));
      }
    }

    Widget dimension(String label, TextEditingController controller) =>
        AppTextField.form(
          controller: controller,
          textDirection: TextDirection.ltr,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: '$label (px)'),
          onChanged: (_) => dimensions(),
          validator: (_) =>
              validVideoDimensions(
                int.tryParse(width.text),
                int.tryParse(height.text),
              )
              ? null
              : context.l10n.evenDimensions648192Max335Mp,
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.primaryContainer.withValues(alpha: .35),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 68,
                height: 52,
                child: Center(
                  child: AspectRatio(
                    aspectRatio: settings.outputSize.aspectRatio,
                    child: Container(
                      decoration: BoxDecoration(
                        color: colors.surface,
                        border: Border.all(color: colors.primary, width: 2),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText(
                      context.l10n.videoFormat,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    AppText(
                      '${settings.outputSize.width.round()} × ${settings.outputSize.height.round()} · ${settings.videoRate.label}p',
                      textDirection: TextDirection.ltr,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        menu<int>(
          context.l10n.quickPresets,
          -1,
          [
            (-1, context.l10n.chooseDestinationEditDimensions),
            for (final (i, p) in VideoPreset.all.indexed) (i, p.name),
          ],
          (i) {
            if (i < 0) return;
            final p = VideoPreset.all[i];
            width.text = '${p.width}';
            height.text = '${p.height}';
            onChanged(
              settings.copyWith(videoWidth: p.width, videoHeight: p.height),
            );
          },
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(child: dimension(context.l10n.width, width)),
            AppIconButton(
              tooltip: context.l10n.swapDimensions,
              onPressed: () {
                final w = width.text;
                width.text = height.text;
                height.text = w;
                dimensions();
              },
              icon: const Icon(Icons.swap_horiz),
            ),
            Expanded(child: dimension(context.l10n.height, height)),
          ],
        ),
        menu<VideoRate>(context.l10n.frameRateProgressive, settings.videoRate, [
          for (final rate in VideoRate.values) (rate, '${rate.label} fps'),
        ], (rate) => onChanged(settings.copyWith(videoRate: rate))),
        AppText.caption(
          context
              .l10n
              .resolutionChangesKeepDrawingCoordinatesDifferentAspectRatioChangesVisibleCanvas,
        ),
        const SizedBox(height: 8),
        FormField<bool>(
          validator: (_) =>
              settings.isTransparent && !settings.movCodec.supportsAlpha
              ? context.l10n.chooseProRes44444444XqTransparency
              : null,
          builder: (field) => field.hasError
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: AppText(
                    field.errorText!,
                    style: TextStyle(color: colors.error),
                  ),
                )
              : const SizedBox.shrink(),
        ),
        ExpansionTile(
          maintainState: true,
          tilePadding: EdgeInsets.zero,
          title: AppText(context.l10n.editingAudio),
          subtitle: AppText(
            '${settings.movCodec.label} · ${settings.audioSampleRate / 1000} kHz',
          ),
          children: [
            menu<MovCodec>(context.l10n.movCodec, settings.movCodec, [
              for (final c in MovCodec.values) (c, c.label),
            ], (c) => onChanged(settings.copyWith(movCodec: c))),
            if (settings.isTransparent && !settings.movCodec.supportsAlpha)
              AppText(
                context.l10n.transparencyProResCodecRequirement,
                style: TextStyle(color: colors.error),
              ),
            AppText.caption(context.l10n.movRec709SdrMp4H264ProResDoesNotAdd),
            menu<int>(context.l10n.audioChannels, settings.audioChannels, [
              (1, context.l10n.mono),
              (2, context.l10n.stereo),
            ], (v) => onChanged(settings.copyWith(audioChannels: v))),
            menu<int>(context.l10n.audioSampleRate, settings.audioSampleRate, [
              (44100, '44.1 kHz'),
              (48000, '48 kHz'),
              (96000, '96 kHz · MOV'),
            ], (v) => onChanged(settings.copyWith(audioSampleRate: v))),
            AppTextField.form(
              controller: timecode,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(
                labelText: context.l10n.startingTimecodeNdfMov,
                hintText: '00:00:00:00',
              ),
              validator: (v) => validTimecode(v ?? '', settings.videoRate)
                  ? null
                  : context.l10n.useHhMmSsFfWithinSelectedRate,
              onChanged: (v) {
                if (validTimecode(v, settings.videoRate)) {
                  onChanged(settings.copyWith(startTimecode: v));
                }
              },
            ),
            const SizedBox(height: 12),
            AppText.caption(
              context
                  .l10n
                  .progressiveSquarePixelsInterlacedAnamorphicHdr360StereoscopicProjectsNotSupported,
            ),
          ],
        ),
      ],
    );
  }
}
