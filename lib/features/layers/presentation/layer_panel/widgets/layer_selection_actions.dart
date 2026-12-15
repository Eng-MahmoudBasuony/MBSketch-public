part of '../layers_workspace.dart';

class _LayerSelectionActions extends StatelessWidget {
  const _LayerSelectionActions(this.editor, this.state);
  final EditorCubit editor;
  final EditorState state;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selected = state.selection.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        textDirection: TextDirection.ltr,
        children: [
          Expanded(
            child: AppButton.secondaryIcon(
              onPressed: selected
                  ? () => showLayerMoveDialog(context, editor)
                  : null,
              icon: const Icon(Icons.open_with, size: 16),
              label: AppText(
                context.l10n.moveSelection,
                style: theme.textTheme.labelSmall,
              ),
            ),
          ),
          _action(
            context.l10n.duplicate,
            Icons.copy,
            selected ? editor.duplicate : null,
          ),
          _action(
            context.l10n.group,
            Icons.group_work_outlined,
            state.selection.length > 1 ? editor.group : null,
          ),
          _action(
            context.l10n.delete,
            Icons.delete_outline,
            selected ? editor.deleteSelection : null,
          ),
          SizedBox(
            width: 28,
            child: PopupMenuButton<String>(
              enabled: selected,
              tooltip: context.l10n.moreLayerActions,
              icon: const Icon(Icons.more_horiz, size: 18),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 28),
              onSelected: (value) =>
                  value == 'ungroup' ? editor.ungroup() : editor.align(value),
              itemBuilder: (_) => [
                if (state.scene.graphics.any(
                  (g) => state.selection.contains(g.id) && g.groupId != null,
                ))
                  PopupMenuItem(
                    value: 'ungroup',
                    child: AppText(context.l10n.ungroup),
                  ),
                PopupMenuItem(
                  value: 'left',
                  child: AppText(context.l10n.alignLeft),
                ),
                PopupMenuItem(
                  value: 'center',
                  child: AppText(context.l10n.alignCenter),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _action(String label, IconData icon, VoidCallback? action) =>
      AppIconButton(
        tooltip: label,
        visualDensity: VisualDensity.compact,
        constraints: const BoxConstraints(minWidth: 28, minHeight: 32),
        padding: const EdgeInsets.all(4),
        onPressed: action,
        icon: Icon(icon, size: 18),
      );
}
