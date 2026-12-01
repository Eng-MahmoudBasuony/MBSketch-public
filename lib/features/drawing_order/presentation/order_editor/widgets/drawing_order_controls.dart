import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';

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
          const LText('Drawing order'),
          if (!active) ...[
            OutlinedButton.icon(
              onPressed: previewBusy ? null : onStartScene,
              icon: const Icon(Icons.format_list_numbered),
              label: const LText('Order whole scene'),
            ),
            OutlinedButton.icon(
              onPressed: canStartSelection && !previewBusy
                  ? onStartSelection
                  : null,
              icon: const Icon(Icons.select_all),
              label: const LText('Order selection'),
            ),
          ] else ...[
            Text(
              context.tr('Remaining elements: {count}', {
                'count': remainingCount,
              }),
            ),
            OutlinedButton.icon(
              onPressed: canUndo && !previewBusy ? onUndo : null,
              icon: const Icon(Icons.undo),
              label: const LText('Undo last choice'),
            ),
            OutlinedButton.icon(
              onPressed: previewBusy ? null : onReset,
              icon: const Icon(Icons.restart_alt),
              label: const LText('Restart order'),
            ),
            OutlinedButton.icon(
              onPressed: previewBusy ? null : onPreview,
              icon: Icon(previewing ? Icons.stop : Icons.play_arrow),
              label: LText(previewing ? 'Stop preview' : 'Preview'),
            ),
            TextButton(onPressed: onCancel, child: const LText('Cancel')),
            FilledButton(
              onPressed: previewBusy ? null : onApply,
              child: const LText('Apply'),
            ),
          ],
        ],
      ),
      if (active) ...[
        const SizedBox(height: _controlGap),
        LText(
          selectionOnly
              ? 'Selected elements keep their slots; clicks change their order within those slots.'
              : 'Clicked elements draw first; the remaining elements keep their relative order.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        LText(
          'Visible group members keep their relative order; hidden elements keep their positions.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
      if (errorKey case final error?) ...[
        const SizedBox(height: _controlGap),
        Semantics(
          liveRegion: true,
          child: LText(
            error,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      ],
    ],
  );
}
