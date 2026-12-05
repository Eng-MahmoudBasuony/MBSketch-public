import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../domain/audio_leveling.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

class LoudnessRow extends StatelessWidget {
  const LoudnessRow({
    super.key,
    required this.entry,
    required this.result,
    required this.selected,
    required this.onSelected,
    required this.onAudition,
  });
  final NarrationEntry entry;
  final PreparedAudioLevel? result;
  final bool selected;
  final ValueChanged<bool>? onSelected;
  final Future<void> Function(NarrationEntry, AudioClip, String) onAudition;
  String measured(LoudnessMeasurement m) =>
      m.integrated?.toStringAsFixed(1) ?? '—';
  @override
  Widget build(BuildContext context) {
    final row = result;
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected ? colors.primary : colors.outlineVariant,
          ),
        ),
        color: selected
            ? colors.surfaceContainerHigh
            : colors.surfaceContainerLow,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: selected,
                title: AppText(entry.audio.clip.name),
                onChanged: onSelected == null
                    ? null
                    : (v) => onSelected!(v ?? false),
              ),
              if (row != null) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      !row.atTarget
                          ? Icons.warning_amber_rounded
                          : row.changed
                          ? Icons.check_circle_outline
                          : Icons.check,
                      size: 20,
                      color: row.atTarget ? colors.primary : colors.error,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AppText(
                        !row.before.audible
                            ? context.l10n.noMeasurableLoudnessRecordingRetained
                            : !row.atTarget
                            ? context.l10n.targetNotReachedSafely
                            : row.changed
                            ? context.l10n.leveledAudioPrepared
                            : context.l10n.alreadyAtTargetUnchanged,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: AppText.caption(
                    '${measured(row.before)} → ${measured(row.after)} LUFS',
                  ),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    AppButton.textIcon(
                      onPressed: () => onAudition(
                        row.entry,
                        row.entry.audio.clip,
                        'Listen before',
                      ),
                      icon: const Icon(Icons.play_arrow),
                      label: AppText(context.l10n.listenBefore),
                    ),
                    AppButton.textIcon(
                      onPressed: () =>
                          onAudition(row.entry, row.output, 'Listen after'),
                      icon: const Icon(Icons.play_arrow),
                      label: AppText(context.l10n.listenAfter),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
