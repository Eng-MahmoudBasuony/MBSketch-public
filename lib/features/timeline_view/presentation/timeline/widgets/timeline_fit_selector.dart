import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../timeline_view_cubit.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';

class TimelineFitSelector extends StatelessWidget {
  const TimelineFitSelector({
    super.key,
    required this.active,
    required this.compact,
    required this.allowSelection,
    required this.onChoose,
  });
  final TimelineFit active;
  final bool compact;
  final bool allowSelection;
  final ValueChanged<TimelineFit> onChoose;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final entries = [
      (TimelineFit.project, context.l10n.fitProject),
      (TimelineFit.scene, context.l10n.fitCurrentScene),
      (TimelineFit.selection, context.l10n.fitSelection),
    ];
    bool enabled(TimelineFit mode) =>
        mode != TimelineFit.selection || allowSelection;
    if (compact) {
      return PopupMenuButton<TimelineFit>(
        tooltip: context.l10n.displayPlaybackRange,
        onSelected: onChoose,
        itemBuilder: (_) => [
          for (final (mode, title) in entries)
            CheckedPopupMenuItem(
              value: mode,
              checked: active == mode,
              enabled: enabled(mode),
              child: AppText(title),
            ),
        ],
        child: Container(
          constraints: const BoxConstraints(
            minHeight: kMinInteractiveDimension,
          ),
          padding: const EdgeInsets.all(10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: AppText(
                  entries.where((e) => e.$1 == active).firstOrNull?.$2 ??
                      context.l10n.timelineView,
                ),
              ),
              const Icon(Icons.expand_more, size: 18),
            ],
          ),
        ),
      );
    }
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(7),
      ),
      padding: const EdgeInsets.all(3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (mode, title) in entries)
            AppButton.text(
              key: ValueKey('timeline-fit-${mode.name}'),
              style: TextButton.styleFrom(
                minimumSize: const Size(118, 36),
                backgroundColor: active == mode
                    ? colors.primaryContainer
                    : null,
                foregroundColor: active == mode
                    ? colors.onPrimaryContainer
                    : colors.onSurfaceVariant,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
              onPressed: enabled(mode) ? () => onChoose(mode) : null,
              child: AppText(title),
            ),
        ],
      ),
    );
  }
}
