import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../editor/application/editor_cubit.dart';
import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/fields/numeric_field.dart';
import 'layer_move_cubit.dart';
import '../../domain/layer_operations.dart';
import '../layer_panel/widgets/layer_artwork_preview.dart';
import '../layer_panel/widgets/layer_controls_theme.dart';

Future<void> showLayerMoveDialog(
  BuildContext context,
  EditorCubit editor,
) async {
  final draft = LayerMoveCubit(editor);
  final route = DialogRoute<void>(
    context: context,
    builder: (_) => LayerMoveDialog(draft: draft),
  );
  try {
    await Navigator.of(context).push(route);
    await route.completed;
  } finally {
    await draft.close();
  }
}

class LayerMoveDialog extends StatefulWidget {
  const LayerMoveDialog({super.key, required this.draft});
  final LayerMoveCubit draft;
  @override
  State<LayerMoveDialog> createState() => _LayerMoveDialogState();
}

class _LayerMoveDialogState extends State<LayerMoveDialog> {
  final search = TextEditingController();
  bool picking = true;
  bool validPosition = true;
  @override
  void initState() {
    super.initState();
    picking = widget.draft.state.reference == null;
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<LayerMoveCubit, LayerMoveState>(
    bloc: widget.draft,
    builder: (context, state) {
      final draft = widget.draft, theme = Theme.of(context);
      final query = search.text.toLowerCase();
      final options = draft.references
          .where((g) => g.name.toLowerCase().contains(query))
          .toList(growable: false);
      final reference = draft.byId[state.reference];
      final order = state.order;
      final sample = state.preview;
      final relative =
          state.placement == LayerPlacement.before ||
          state.placement == LayerPlacement.after;
      return LayerControlsTheme(
        child: Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
          insetPadding: const EdgeInsets.all(18),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 650, maxHeight: 730),
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          context
                              .tr('Move {count} elements')
                              .replaceAll(
                                '{count}',
                                draft.selected.length.toString(),
                              ),
                          style: theme.textTheme.titleLarge,
                        ),
                      ),
                      IconButton(
                        tooltip: context.tr('Close'),
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  Text(
                    context.tr(
                      'Choose a destination. Internal order is preserved.',
                    ),
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 18),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SegmentedButton<bool>(
                            showSelectedIcon: false,
                            segments: [
                              ButtonSegment(
                                value: true,
                                label: Text(
                                  context.tr('Relative to an element'),
                                ),
                              ),
                              ButtonSegment(
                                value: false,
                                label: Text(context.tr('Position in order')),
                              ),
                            ],
                            selected: {relative},
                            onSelectionChanged: (v) => draft.choose(
                              v.single
                                  ? LayerPlacement.before
                                  : LayerPlacement.position,
                            ),
                          ),
                          const SizedBox(height: 16),
                          if (relative) ...[
                            Text(
                              context.tr('Reference element'),
                              style: theme.textTheme.titleSmall,
                            ),
                            if (picking || reference == null) ...[
                              TextField(
                                controller: search,
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                  hintText: context.tr(
                                    'Search by name or thumbnail…',
                                  ),
                                  prefixIcon: const Icon(
                                    Icons.search,
                                    size: 18,
                                  ),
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
                                      title: Text(
                                        g.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      onTap: () {
                                        draft.choose(
                                          state.placement,
                                          reference: g.id,
                                        );
                                        setState(() => picking = false);
                                      },
                                    );
                                  },
                                ),
                              ),
                            ] else
                              ListTile(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  side: BorderSide(
                                    color: theme.colorScheme.outlineVariant,
                                  ),
                                ),
                                leading: SizedBox(
                                  width: 48,
                                  child: LayerArtworkPreview(
                                    graphic: reference,
                                    artworks: draft.editor.artworks,
                                    height: 48,
                                  ),
                                ),
                                title: Text(reference.name),
                                trailing: const Icon(Icons.search),
                                onTap: () => setState(() => picking = true),
                              ),
                            const SizedBox(height: 16),
                            Text(
                              context.tr('New position'),
                              style: theme.textTheme.titleSmall,
                            ),
                            const SizedBox(height: 8),
                            SegmentedButton<LayerPlacement>(
                              showSelectedIcon: false,
                              segments: [
                                ButtonSegment(
                                  value: LayerPlacement.before,
                                  label: Text(
                                    context.tr('Draw before element'),
                                  ),
                                ),
                                ButtonSegment(
                                  value: LayerPlacement.after,
                                  label: Text(context.tr('Draw after element')),
                                ),
                              ],
                              selected: {state.placement},
                              onSelectionChanged: (v) => draft.choose(v.single),
                            ),
                          ] else
                            NumericField(
                              label: 'Drawing position',
                              value: state.position.toDouble(),
                              validator: (text) {
                                final value = int.tryParse(text ?? '');
                                return value != null &&
                                        value >= 1 &&
                                        value <= draft.positionCount
                                    ? null
                                    : context.tr(
                                        'Enter a valid drawing position.',
                                      );
                              },
                              onValidityChanged: (v) {
                                if (validPosition != v) {
                                  setState(() => validPosition = v);
                                }
                              },
                              onChanged: (v) => draft.choose(
                                LayerPlacement.position,
                                position: v.round(),
                              ),
                            ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            children: [
                              TextButton(
                                onPressed: () =>
                                    draft.choose(LayerPlacement.first),
                                child: Text(context.tr('Draw first')),
                              ),
                              TextButton(
                                onPressed: () =>
                                    draft.choose(LayerPlacement.last),
                                child: Text(context.tr('Draw last')),
                              ),
                            ],
                          ),
                          const Divider(),
                          Text(
                            context.tr('Drawing order preview'),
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
                                      border: Border.all(
                                        color: theme.colorScheme.outlineVariant,
                                      ),
                                    ),
                                    child: Column(
                                      children: [
                                        Text(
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
                                        Text(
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
                          Text(
                            context.tr(
                              'Reordering changes drawing timing and overlap.',
                            ),
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (state.error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          context.tr(state.error!),
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  Row(
                    textDirection: TextDirection.ltr,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(context.tr('Cancel')),
                      ),
                      const Spacer(),
                      FilledButton(
                        onPressed:
                            order == null ||
                                (state.placement == LayerPlacement.position &&
                                    !validPosition)
                            ? null
                            : () {
                                if (draft.apply()) Navigator.pop(context);
                              },
                        child: Text(context.tr('Apply move')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
