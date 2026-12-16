import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../domain/sessions/playback_scope_cubit.dart';
import '../timeline_time_label.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

/// Range presentation only. The caller owns scope truth and dialog coordination.
/// No clock listener, controller or playback resource is owned by this Widget.
class TimelineRangeControls extends StatelessWidget {
  const TimelineRangeControls({
    super.key,
    required this.scope,
    required this.onLoopChanged,
    required this.onAdjustRange,
  });

  final PlaybackScopeState scope;
  final ValueChanged<bool> onLoopChanged;
  final VoidCallback onAdjustRange;

  @override
  Widget build(BuildContext context) {
    final range = scope.range;
    final type = switch (scope.mode) {
      PlaybackScope.project => context.l10n.project,
      PlaybackScope.scene => context.l10n.scene,
      PlaybackScope.selection => context.l10n.selection,
    };
    final reason = scope.reason;
    final scopeLabel = scope.name.isEmpty
        ? reason == null
              ? context.l10n.noPlayableSegmentAvailable
              : context.localizeMessage(reason)
        : scope.name;
    Widget bound(String label, double? value) => Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      children: [
        AppText(label, style: Theme.of(context).textTheme.labelMedium),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerLowest,
            border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
            borderRadius: BorderRadius.circular(5),
          ),
          child: AppText(
            value == null ? '--:--' : timelineTimeLabel(value),
            textDirection: TextDirection.ltr,
          ),
        ),
      ],
    );
    return Wrap(
      spacing: 14,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Tooltip(
          message: scopeLabel,
          child: SizedBox(
            width: 160,
            child: AppText.label(
              '$type · $scopeLabel',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        bound(context.l10n.rangeStart, range?.start),
        bound(context.l10n.rangeEnd, range?.end),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Checkbox(
              value: scope.loop,
              onChanged: scope.playable
                  ? (v) => onLoopChanged(v ?? false)
                  : null,
            ),
            Flexible(
              child: AppText(
                context.l10n.loopRange,
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ),
          ],
        ),
        if (scope.mode == PlaybackScope.selection)
          AppButton.textIcon(
            onPressed: range == null ? null : onAdjustRange,
            icon: const Icon(Icons.timelapse, size: 18),
            label: AppText(context.l10n.adjustPreviewRange),
          ),
      ],
    );
  }
}
