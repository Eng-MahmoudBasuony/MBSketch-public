part of '../layer_move_dialog.dart';

class _LayerReferencePicker extends StatelessWidget {
  const _LayerReferencePicker({
    required this.draft,
    required this.state,
    required this.search,
    required this.picking,
    required this.onPicking,
  });
  final LayerMoveCubit draft;
  final LayerMoveState state;
  final TextEditingController search;
  final bool picking;
  final ValueChanged<bool> onPicking;
  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<TextEditingValue>(
        valueListenable: search,
        builder: (context, value, _) {
          final query = value.text.toLowerCase();
          final options = draft.references
              .where((g) => g.name.toLowerCase().contains(query))
              .toList(growable: false);
          final reference = draft.byId[state.reference];
          final theme = Theme.of(context);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppText(
                context.l10n.referenceElement,
                style: theme.textTheme.titleSmall,
              ),
              if (picking || reference == null) ...[
                AppTextField(
                  controller: search,
                  decoration: InputDecoration(
                    hintText: context.l10n.searchByNameThumbnail,
                    prefixIcon: const Icon(Icons.search, size: 18),
                  ),
                ),
                SizedBox(
                  height: 150,
                  child: ListView.builder(
                    itemCount: options.length,
                    itemBuilder: (ctx, i) {
                      final g = options[i];
                      return ListTile(
                        dense: true,
                        leading: SizedBox(
                          width: 40,
                          child: LayerArtworkPreview(
                            graphic: g,
                            artworks: draft.editor.artworks,
                            height: 40,
                          ),
                        ),
                        title: AppText(
                          g.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () {
                          draft.choose(state.placement, reference: g.id);
                          onPicking(false);
                        },
                      );
                    },
                  ),
                ),
              ] else
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: BorderSide(color: theme.colorScheme.outlineVariant),
                  ),
                  leading: SizedBox(
                    width: 48,
                    child: LayerArtworkPreview(
                      graphic: reference,
                      artworks: draft.editor.artworks,
                      height: 48,
                    ),
                  ),
                  title: AppText(reference.name),
                  trailing: const Icon(Icons.search),
                  onTap: () => onPicking(true),
                ),
              const SizedBox(height: 16),
              AppText(
                context.l10n.newPosition,
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              SegmentedButton<LayerPlacement>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: LayerPlacement.before,
                    label: AppText(context.l10n.drawBeforeElement),
                  ),
                  ButtonSegment(
                    value: LayerPlacement.after,
                    label: AppText(context.l10n.drawAfterElement),
                  ),
                ],
                selected: {state.placement},
                onSelectionChanged: (v) => draft.choose(v.single),
              ),
            ],
          );
        },
      );
}
