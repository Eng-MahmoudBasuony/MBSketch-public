part of '../layer_move_dialog.dart';

class _LayerOrderPreview extends StatelessWidget {
  const _LayerOrderPreview({required this.draft, required this.state});
  final LayerMoveCubit draft;
  final LayerMoveState state;
  @override
  Widget build(BuildContext context) {
    final sample = state.preview;
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppText(
          context.l10n.drawingOrderPreview,
          style: theme.textTheme.titleSmall,
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 112,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: sample.length,
            separatorBuilder: (_, i) => const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Icon(Icons.chevron_right, size: 16),
            ),
            itemBuilder: (ctx, i) {
              final entry = sample[i];
              final g = draft.byId[entry.id]!;
              return SizedBox(
                width: 100,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: theme.colorScheme.outlineVariant),
                  ),
                  child: Column(
                    children: [
                      AppText(
                        '${entry.position}',
                        textDirection: TextDirection.ltr,
                        style: theme.textTheme.labelSmall,
                      ),
                      Expanded(
                        child: LayerArtworkPreview(
                          graphic: g,
                          artworks: draft.editor.artworks,
                          height: 60,
                        ),
                      ),
                      AppText(
                        g.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        AppText(
          context.l10n.reorderingChangesDrawingTimingOverlap,
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}
