import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/buttons/app_icon_button.dart';

class TimelineNavigation extends StatelessWidget {
  const TimelineNavigation({
    super.key,
    required this.span,
    required this.showPlayhead,
    required this.zoom,
  });
  final double span;
  final VoidCallback showPlayhead;
  final ValueChanged<double> zoom;
  @override
  Widget build(BuildContext context) {
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      children: [
        AppButton.secondaryIcon(
          onPressed: showPlayhead,
          icon: const Icon(Icons.my_location, size: 18),
          label: AppText(context.l10n.showPlayhead),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIconButton(
              tooltip: context.l10n.timelineZoomOut,
              onPressed: () => zoom(1.25),
              icon: const Icon(Icons.remove),
            ),
            Flexible(
              child: Tooltip(
                message: context.l10n.visibleTime,
                child: AppText(
                  '${context.l10n.displayedPeriod}: \u2066${span.toStringAsFixed(1)}\u2069 ${context.l10n.secondsUnit}',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
            ),
            AppIconButton(
              tooltip: context.l10n.timelineZoom,
              onPressed: () => zoom(.8),
              icon: const Icon(Icons.add),
            ),
          ],
        ),
      ],
    );
  }
}
