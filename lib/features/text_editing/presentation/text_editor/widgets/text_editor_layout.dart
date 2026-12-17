import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../text_editor_cubit.dart';
import 'text_preview_panel.dart';

class TextEditorLayout extends StatelessWidget {
  const TextEditorLayout({
    super.key,
    required this.state,
    required this.controls,
    required this.editing,
    required this.importing,
  });
  final TextEditorState state;
  final Widget controls;
  final bool editing, importing;
  @override
  Widget build(BuildContext context) {
    final previewPanel = TextPreviewPanel(state: state);
    return AppDialog.alert(
      title: AppText((editing ? context.l10n.editText : context.l10n.addText)),
      content: SizedBox(
        width: 880,
        child: SingleChildScrollView(
          child: LayoutBuilder(
            builder: (context, box) => box.maxWidth >= 680
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: controls),
                      const SizedBox(width: 28),
                      Expanded(child: previewPanel),
                    ],
                  )
                : Column(
                    children: [
                      controls,
                      const SizedBox(height: 24),
                      previewPanel,
                    ],
                  ),
          ),
        ),
      ),
      actions: [
        AppButton.text(
          onPressed: () => Navigator.pop(context),
          child: AppText(context.l10n.cancel),
        ),
        AppButton.primaryIcon(
          onPressed:
              state.valid &&
                  !state.busy &&
                  !importing &&
                  state.preview != null &&
                  state.error == null
              ? () => Navigator.pop(context, state.graphic)
              : null,
          icon: Icon(editing ? Icons.check : Icons.add),
          label: AppText(editing ? context.l10n.apply : context.l10n.addText),
        ),
      ],
    );
  }
}
