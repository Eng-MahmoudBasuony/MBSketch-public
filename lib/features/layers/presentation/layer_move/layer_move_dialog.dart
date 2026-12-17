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

part 'widgets/layer_move_actions.dart';
part 'widgets/layer_order_preview.dart';
part 'widgets/layer_reference_picker.dart';
part 'widgets/layer_destination.dart';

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
  Widget build(BuildContext context) =>
      BlocBuilder<LayerMoveCubit, LayerMoveState>(
        bloc: widget.draft,
        builder: (context, state) {
          final draft = widget.draft, theme = Theme.of(context);

          return LayerControlsTheme(
            child: AppDialog.surface(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
              insetPadding: const EdgeInsets.all(18),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 650,
                  maxHeight: 730,
                ),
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
                              _LayerDestination(
                                draft: draft,
                                state: state,
                                search: search,
                                picking: picking,
                                onPicking: (value) =>
                                    setState(() => picking = value),
                                onValid: (v) {
                                  if (validPosition != v) {
                                    setState(() => validPosition = v);
                                  }
                                },
                              ),
                              const Divider(),
                              _LayerOrderPreview(draft: draft, state: state),
                            ],
                          ),
                        ),
                      ),
                      _LayerMoveActions(
                        draft: draft,
                        state: state,
                        validPosition: validPosition,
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
