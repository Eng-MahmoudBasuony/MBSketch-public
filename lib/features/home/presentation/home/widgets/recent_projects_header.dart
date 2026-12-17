part of 'recent_projects.dart';

class _RecentProjectsHeader extends StatelessWidget {
  const _RecentProjectsHeader({
    required this.count,
    required this.onClear,
    required this.onSearch,
  });
  final int count;
  final VoidCallback? onClear;
  final ValueChanged<String>? onSearch;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Row(
        children: [
          Expanded(
            child: AppText(
              context.l10n.recentProjects,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
          AppText.caption('$count'),
          const SizedBox(width: 12),
          AppIconButton(
            tooltip: context.l10n.clearRecentProjects,
            icon: const Icon(Icons.playlist_remove),
            onPressed: onClear,
          ),
        ],
      ),
      if (onSearch != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 340),
              child: AppTextField(
                onChanged: onSearch,
                decoration: InputDecoration(
                  hintText: context.l10n.searchProjects,
                  prefixIcon: const Icon(Icons.search),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}
