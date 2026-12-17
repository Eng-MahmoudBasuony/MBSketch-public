part of '../layer_move_dialog.dart';

class _LayerDestination extends StatelessWidget {
  const _LayerDestination({
    required this.draft,
    required this.state,
    required this.search,
    required this.picking,
    required this.onPicking,
    required this.onValid,
  });
  final LayerMoveCubit draft;
  final LayerMoveState state;
  final TextEditingController search;
  final bool picking;
  final ValueChanged<bool> onPicking;
  final ValueChanged<bool> onValid;
  @override
  Widget build(BuildContext context) {
    final relative =
        state.placement == LayerPlacement.before ||
        state.placement == LayerPlacement.after;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(
              value: true,
              label: AppText(context.l10n.relativeElement),
            ),
            ButtonSegment(
              value: false,
              label: AppText(context.l10n.positionOrder),
            ),
          ],
          selected: {relative},
          onSelectionChanged: (v) => draft.choose(
            v.single ? LayerPlacement.before : LayerPlacement.position,
          ),
        ),
        const SizedBox(height: 16),
        if (relative) ...[
          _LayerReferencePicker(
            draft: draft,
            state: state,
            search: search,
            picking: picking,
            onPicking: onPicking,
          ),
        ] else
          NumericField(
            label: context.l10n.drawingPosition,
            value: state.position.toDouble(),
            validator: (text) {
              final value = int.tryParse(text ?? '');
              return value != null && value >= 1 && value <= draft.positionCount
                  ? null
                  : context.l10n.enterValidDrawingPosition;
            },
            onValidityChanged: onValid,
            onChanged: (v) =>
                draft.choose(LayerPlacement.position, position: v.round()),
          ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: [
            AppButton.text(
              onPressed: () => draft.choose(LayerPlacement.first),
              child: AppText(context.l10n.drawFirst),
            ),
            AppButton.text(
              onPressed: () => draft.choose(LayerPlacement.last),
              child: AppText(context.l10n.drawLast),
            ),
          ],
        ),
      ],
    );
  }
}
