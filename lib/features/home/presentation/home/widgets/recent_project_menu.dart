part of 'recent_project_card.dart';

class _RecentProjectMenu extends StatelessWidget {
  const _RecentProjectMenu({
    required this.index,
    required this.count,
    required this.hasPath,
    required this.canReveal,
    required this.onAction,
  });
  final int index, count;
  final bool hasPath, canReveal;
  final ValueChanged<String> onAction;
  PopupMenuItem<String> item(
    String value,
    String text,
    IconData icon, {
    bool enabled = true,
  }) => PopupMenuItem(
    value: value,
    enabled: enabled,
    child: Row(
      children: [
        Icon(icon, size: 19),
        const SizedBox(width: 12),
        Expanded(child: AppText(text)),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => AppMenuButton<String>(
    tooltip: context.l10n.projectActions,
    icon: const Icon(Icons.more_horiz),
    onSelected: onAction,
    itemBuilder: (_) => [
      item('open', context.l10n.openProject, Icons.folder_open),
      item(
        'reveal',
        context.l10n.showFinder,
        Icons.folder_outlined,
        enabled: canReveal && hasPath,
      ),
      item('copy', context.l10n.copyFilePath, Icons.copy, enabled: hasPath),
      const PopupMenuDivider(),
      item('up', context.l10n.moveUp, Icons.arrow_upward, enabled: index > 0),
      item(
        'down',
        context.l10n.moveDown,
        Icons.arrow_downward,
        enabled: index < count - 1,
      ),
      const PopupMenuDivider(),
      item('remove', context.l10n.removeRecents, Icons.remove_circle_outline),
    ],
  );
}
