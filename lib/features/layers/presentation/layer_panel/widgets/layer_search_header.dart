part of '../layers_workspace.dart';

class _LayerSearchHeader extends StatelessWidget {
  const _LayerSearchHeader({
    required this.count,
    required this.panel,
    required this.search,
    required this.navigation,
  });
  final int count;
  final LayerPanelCubit panel;
  final TextEditingController search;
  final LayerPanelState navigation;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 0),
          child: Row(
            textDirection: TextDirection.ltr,
            children: [
              Expanded(
                child: AppText(
                  '${context.l10n.layers} ($count)',
                  textAlign: TextAlign.left,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              SizedBox(
                height: 28,
                child: PopupMenuButton<LayerFilter>(
                  tooltip: context.l10n.filterLayers,
                  icon: const Icon(Icons.filter_alt_outlined, size: 18),
                  onSelected: (v) {
                    panel.filter(v == LayerFilter.selection);
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: LayerFilter.all,
                      child: AppText(context.l10n.allLayers),
                    ),
                    PopupMenuItem(
                      value: LayerFilter.selection,
                      child: AppText(context.l10n.selectedLayersOnly),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: SizedBox(
            height: 30,
            child: AppTextField(
              controller: search,
              onChanged: panel.search,
              style: theme.textTheme.bodySmall,
              decoration: InputDecoration(
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                hintText: context.l10n.searchElements,
                suffixIcon: const Icon(Icons.search, size: 16),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 4),
          child: AppText(
            (navigation.query.isEmpty && !navigation.selectionOnly
                ? context.l10n.topLayersDrawLast
                : context.l10n.clearFiltersDragLayers),
            style: theme.textTheme.labelSmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
