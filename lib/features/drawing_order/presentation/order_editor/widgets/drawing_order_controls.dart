import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

/// Displays the draft contract; the session/document owners handle every intent.
class DrawingOrderControls extends StatelessWidget {
  const DrawingOrderControls({
    super.key,
    required this.active,
    required this.canStartSelection,
    required this.canUndo,
    required this.remainingCount,
    required this.selectionOnly,
    required this.onStartScene,
    required this.onStartSelection,
    required this.onUndo,
    required this.onReset,
    required this.onPreview,
    required this.onCancel,
    required this.onApply,
    this.previewBusy = false,
    this.previewing = false,
    this.errorKey,
  });

  final bool active,
      canStartSelection,
      canUndo,
      selectionOnly,
      previewBusy,
      previewing;
  final int remainingCount;
  final String? errorKey;
  final VoidCallback onStartScene, onStartSelection, onUndo, onReset;
  final VoidCallback onPreview, onCancel, onApply;

  static const _controlGap = 8.0;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: _controlGap,
        runSpacing: _controlGap,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          AppText(context.l10n.drawingOrder),
          if (!active) ...[
            AppButton.secondaryIcon(
              onPressed: previewBusy ? null : onStartScene,
              icon: const Icon(Icons.format_list_numbered),
              label: AppText(context.l10n.orderWholeScene),
            ),
            AppButton.secondaryIcon(
              onPressed: canStartSelection && !previewBusy
                  ? onStartSelection
                  : null,
              icon: const Icon(Icons.select_all),
              label: AppText(context.l10n.orderSelection),
            ),
          ] else ...[
            AppText(context.l10n.remainingElements(remainingCount)),
            AppButton.secondaryIcon(
              onPressed: canUndo && !previewBusy ? onUndo : null,
              icon: const Icon(Icons.undo),
              label: AppText(context.l10n.undoLastChoice),
            ),
            AppButton.secondaryIcon(
              onPressed: previewBusy ? null : onReset,
              icon: const Icon(Icons.restart_alt),
              label: AppText(context.l10n.restartOrder),
            ),
            AppButton.secondaryIcon(
              onPressed: previewBusy ? null : onPreview,
              icon: Icon(previewing ? Icons.stop : Icons.play_arrow),
              label: AppText(
                previewing ? context.l10n.stopPreview : context.l10n.preview,
              ),
            ),
            AppButton.text(
              onPressed: onCancel,
              child: AppText(context.l10n.cancel),
            ),
            AppButton.primary(
              onPressed: previewBusy ? null : onApply,
              child: AppText(context.l10n.apply),
            ),
          ],
        ],
      ),
      if (active) ...[
        const SizedBox(height: _controlGap),
        AppText.caption(
          selectionOnly
              ? context
                    .l10n
                    .selectedElementsKeepTheirSlotsClicksChangeTheirOrderWithinSlots
              : context
                    .l10n
                    .clickedElementsDrawFirstRemainingElementsKeepTheirRelativeOrder,
        ),
        AppText.caption(
          context
              .l10n
              .visibleGroupMembersKeepTheirRelativeOrderHiddenElementsKeepTheirPositions,
        ),
      ],
      if (errorKey case final error?) ...[
        const SizedBox(height: _controlGap),
        Semantics(
          liveRegion: true,
          child: AppText(
            context.localizeMessage(error),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      ],
    ],
  );
}
