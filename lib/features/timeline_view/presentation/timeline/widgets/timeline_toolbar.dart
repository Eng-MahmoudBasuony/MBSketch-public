import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../timeline_view_cubit.dart';
import 'timeline_fit_selector.dart';
import 'timeline_navigation.dart';
import '../../../../design_system/presentation/buttons/app_icon_button.dart';

class TimelineToolbar extends StatelessWidget {
  const TimelineToolbar({
    super.key,
    required this.playbackControls,
    required this.rangeControls,
    required this.onAdd,
    required this.active,
    required this.allowSelection,
    required this.state,
    required this.onChoose,
    required this.onZoom,
    required this.showPlayhead,
  });
  final Widget playbackControls;
  final Widget? rangeControls;
  final VoidCallback onAdd;
  final TimelineFit active;
  final bool allowSelection;
  final TimelineViewState state;
  final ValueChanged<TimelineFit> onChoose;
  final ValueChanged<double> onZoom;
  final VoidCallback showPlayhead;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final available =
            constraints.maxWidth / MediaQuery.textScalerOf(context).scale(1);
        final narrow = available < 1100;
        final fits = TimelineFitSelector(
          active: active,
          compact: available < 600,
          allowSelection: allowSelection,
          onChoose: onChoose,
        );
        final navigation = TimelineNavigation(
          span: state.span,
          showPlayhead: showPlayhead,
          zoom: onZoom,
        );
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 6),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: playbackControls),
                      if (!narrow) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: AppText.label(
                            context.l10n.displayPlaybackRange,
                          ),
                        ),
                        fits,
                      ],
                      AppIconButton(
                        tooltip: context.l10n.addSceneMenuAction,
                        onPressed: onAdd,
                        icon: const Icon(Icons.add_box_outlined),
                      ),
                    ],
                  ),
                  if (narrow)
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          AppText(
                            context.l10n.displayPlaybackRange,
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                          fits,
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Divider(height: 1, color: colors.outlineVariant),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: narrow
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ?rangeControls,
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: navigation,
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        if (rangeControls != null)
                          Expanded(child: rangeControls!)
                        else
                          const Spacer(),
                        navigation,
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }
}
