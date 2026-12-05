import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/fields/numeric_field.dart';
import '../../../../design_system/presentation/settings/settings_widgets.dart';
import 'audio_volume_control.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

class AudioSettingsContent extends StatelessWidget {
  const AudioSettingsContent({
    super.key,
    required this.name,
    required this.start,
    required this.end,
    required this.volume,
    required this.onStart,
    required this.onEnd,
    required this.onVolume,
    required this.onRemove,
    this.drawingOnly = false,
    this.onDrawingOnly,
    this.onManageClips,
    this.scrollable = true,
  });
  final String name;
  final double start, end, volume;
  final ValueChanged<double> onStart, onEnd, onVolume;
  final VoidCallback onRemove;
  final VoidCallback? onManageClips;
  final bool drawingOnly;
  final bool scrollable;
  final ValueChanged<bool>? onDrawingOnly;
  bool get valid => start >= 0 && (end == 0 || end > start);
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final content = Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (onDrawingOnly != null)
            SwitchListTile.adaptive(
              title: AppText(context.l10n.onlyWhileDrawing),
              value: drawingOnly,
              onChanged: onDrawingOnly,
            ),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: .07),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(Icons.audio_file_outlined, color: colors.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: AppText(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),
          const SettingsSection('Audio trim'),
          NumericField(
            label: context.l10n.trimStartSeconds,
            value: start,
            onChanged: onStart,
          ),
          const SizedBox(height: 10),
          NumericField(
            label: context.l10n.trimEndSeconds,
            value: end,
            onChanged: onEnd,
          ),
          const SizedBox(height: 8),
          AppText(
            (valid
                ? context.l10n.use0PlayEndAudio
                : context.l10n.audioTrimEndMustFollowStart),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: valid ? colors.onSurfaceVariant : colors.error,
            ),
          ),
          const SettingsSection('Audio volume'),
          AudioVolumeControl(volume: volume, onChanged: onVolume),
          if (onManageClips != null)
            AppButton.textIcon(
              onPressed: onManageClips,
              icon: const Icon(Icons.queue_music),
              label: AppText(context.l10n.manageSceneAudioClips),
            ),
          const SizedBox(height: 12),
          AppButton.textIcon(
            onPressed: onRemove,
            style: TextButton.styleFrom(foregroundColor: colors.error),
            icon: const Icon(Icons.delete_outline_rounded, size: 20),
            label: AppText(context.l10n.removeAudio),
          ),
        ],
      ),
    );
    return SizedBox(
      width: 420,
      child: scrollable ? SingleChildScrollView(child: content) : content,
    );
  }
}
