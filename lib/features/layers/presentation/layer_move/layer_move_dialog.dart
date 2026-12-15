import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../editor/domain/document/editor_cubit.dart';
import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/fields/numeric_field.dart';
import 'layer_move_cubit.dart';
import '../../domain/layer_operations.dart';
import '../layer_panel/widgets/layer_artwork_preview.dart';
import '../layer_panel/widgets/layer_controls_theme.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/fields/app_text_field.dart';
import '../../../design_system/presentation/typography/app_text.dart';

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
        child: AppDialog.surface(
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
                        child: AppText(
                          context.l10n.moveElements(draft.selected.length),
                          style: theme.textTheme.titleLarge,
                        ),
                      ),
                      AppIconButton(
                        tooltip: context.l10n.close,
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  AppText(
                    context.l10n.chooseDestinationInternalOrderPreserved,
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
                                label: AppText(context.l10n.relativeElement),
                              ),
                              ButtonSegment(
                                value: false,
                                label: AppText(context.l10n.positionOrder),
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
                            AppText(
                              context.l10n.referenceElement,
                              style: theme.textTheme.titleSmall,
                            ),
                            if (picking || reference == null) ...[
                              AppTextField(
                                controller: search,
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                  hintText: context.l10n.searchByNameThumbnail,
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
                                      title: AppText(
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
                                title: AppText(reference.name),
                                trailing: const Icon(Icons.search),
                                onTap: () => setState(() => picking = true),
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
                                  label: AppText(
                                    context.l10n.drawBeforeElement,
                                  ),
                                ),
                                ButtonSegment(
                                  value: LayerPlacement.after,
                                  label: AppText(context.l10n.drawAfterElement),
                                ),
                              ],
                              selected: {state.placement},
                              onSelectionChanged: (v) => draft.choose(v.single),
                            ),
                          ] else
                            NumericField(
                              label: context.l10n.drawingPosition,
                              value: state.position.toDouble(),
                              validator: (text) {
                                final value = int.tryParse(text ?? '');
                                return value != null &&
                                        value >= 1 &&
                                        value <= draft.positionCount
                                    ? null
                                    : context.l10n.enterValidDrawingPosition;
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
                              AppButton.text(
                                onPressed: () =>
                                    draft.choose(LayerPlacement.first),
                                child: AppText(context.l10n.drawFirst),
                              ),
                              AppButton.text(
                                onPressed: () =>
                                    draft.choose(LayerPlacement.last),
                                child: AppText(context.l10n.drawLast),
                              ),
                            ],
                          ),
                          const Divider(),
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
                                      border: Border.all(
                                        color: theme.colorScheme.outlineVariant,
                                      ),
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
                      ),
                    ),
                  ),
                  if (state.error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Semantics(
                        liveRegion: true,
                        child: AppText(
                          context.localizeMessage(state.error!),
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  Row(
                    textDirection: TextDirection.ltr,
                    children: [
                      AppButton.text(
                        onPressed: () => Navigator.pop(context),
                        child: AppText(context.l10n.cancel),
                      ),
                      const Spacer(),
                      AppButton.primary(
                        onPressed:
                            order == null ||
                                (state.placement == LayerPlacement.position &&
                                    !validPosition)
                            ? null
                            : () {
                                if (draft.apply()) Navigator.pop(context);
                              },
                        child: AppText(context.l10n.applyMove),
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
