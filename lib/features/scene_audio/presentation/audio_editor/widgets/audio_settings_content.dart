import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/fields/numeric_field.dart';
import '../../../../design_system/presentation/settings/settings_widgets.dart';
import 'audio_volume_control.dart';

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
              title: const LText('Only while drawing'),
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
                  child: Text(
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
            label: 'Trim start (seconds)',
            value: start,
            onChanged: onStart,
          ),
          const SizedBox(height: 10),
          NumericField(
            label: 'Trim end (seconds)',
            value: end,
            onChanged: onEnd,
          ),
          const SizedBox(height: 8),
          Text(
            context.tr(
              valid
                  ? 'Use 0 to play to the end of the audio.'
                  : 'Audio trim end must follow its start.',
            ),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: valid ? colors.onSurfaceVariant : colors.error,
            ),
          ),
          const SettingsSection('Audio volume'),
          AudioVolumeControl(volume: volume, onChanged: onVolume),
          if (onManageClips != null)
            TextButton.icon(
              onPressed: onManageClips,
              icon: const Icon(Icons.queue_music),
              label: const LText('Manage scene audio clips'),
            ),
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: onRemove,
            style: TextButton.styleFrom(foregroundColor: colors.error),
            icon: const Icon(Icons.delete_outline_rounded, size: 20),
            label: Text(context.tr('Remove audio')),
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
