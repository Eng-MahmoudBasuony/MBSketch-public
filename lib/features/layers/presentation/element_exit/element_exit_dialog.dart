import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../editor/domain/document/editor_cubit.dart';
import '../../../../core/document/domain/element_exit.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/timeline.dart';
import '../../../../core/rendering/renderer.dart';
import '../../../../core/rendering/board_background_painter.dart';
import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/fields/numeric_field.dart';
import 'element_exit_cubit.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/typography/app_text.dart';

part 'widgets/exit_settings.dart';
part 'widgets/exit_preview_painter.dart';
part 'widgets/exit_preview.dart';
part 'exit_playback.dart';

Future<void> showElementExitDialog(
  BuildContext context,
  EditorCubit editor,
  Set<String> ids,
) async {
  if (!editor.state.scene.graphics.any(
    (g) => ids.contains(g.id) && !g.locked,
  )) {
    return;
  }
  await showDialog<void>(
    context: context,
    builder: (_) => _ElementExitDialog(editor: editor, ids: ids),
  );
}

class _ElementExitDialog extends StatefulWidget {
  const _ElementExitDialog({required this.editor, required this.ids});
  final EditorCubit editor;
  final Set<String> ids;
  @override
  State<_ElementExitDialog> createState() => _ElementExitDialogState();
}

class _ElementExitDialogState extends State<_ElementExitDialog>
    with SingleTickerProviderStateMixin {
  late final draft = ElementExitCubit(widget.editor, widget.ids);
  late final playback = AnimationController(vsync: this);
  late final renderer = DoodleRenderer(widget.editor.artworks);
  bool stale = false;
  @override
  void dispose() {
    playback.dispose();
    draft.close();
    super.dispose();
  }

  void edit(VoidCallback intent) {
    playback.stop();
    intent();
  }

  void _pause() {
    playback.stop();
    setState(() {});
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<ElementExitCubit, ElementExitDraftState>(
    bloc: draft,
    builder: (context, state) => AppDialog.alert(
      title: AppText(context.l10n.afterDrawing),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ExitSettings(state: state, draft: draft, edit: edit),
              const SizedBox(height: 12),
              AppButton.secondaryIcon(
                onPressed: state.valid && !state.preparing
                    ? _preparePreview
                    : null,
                icon: const Icon(Icons.preview_outlined),
                label: AppText(
                  (state.preparing
                      ? context.l10n.preparingPreview
                      : context.l10n.previewExit),
                ),
              ),
              if (state.failed)
                AppText(context.l10n.previewCouldNotPreparedRetryReopenDraft),
              if (state.preview case final plan?)
                _ExitPreview(
                  draft: draft,
                  renderer: renderer,
                  plan: plan,
                  playback: playback,
                  onToggle: () => _togglePlayback(plan),
                ),
              if (stale)
                AppText(context.l10n.sceneChangedReopenDraftBeforeApplying),
              AppText(
                context
                    .l10n
                    .appliesSelectedUnlockedElementsCancelLeavesProjectUnchanged,
              ),
            ],
          ),
        ),
      ),
      actions: [
        AppButton.text(
          onPressed: () => Navigator.pop(context),
          child: AppText(context.l10n.cancel),
        ),
        AppButton.primary(
          onPressed: state.valid
              ? () {
                  if (draft.apply()) {
                    Navigator.pop(context);
                  } else {
                    setState(() => stale = true);
                  }
                }
              : null,
          child: AppText(context.l10n.apply),
        ),
      ],
    ),
  );
}
