import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';
import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/settings/settings_inline_menu.dart';
import '../../../design_system/presentation/typography/app_text.dart';
import '../../domain/sessions/video_document_cubit.dart';
import 'video_drawing_settings_cubit.dart';
import 'widgets/video_hand_controls.dart';

Future<void> showVideoDrawingSettingsDialog(
  BuildContext context,
  VideoDocumentCubit document, {
  Future<String?> Function()? importCustomHand,
}) async {
  final draft = VideoDrawingSettingsCubit(document);
  try {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _DrawingSettingsDialog(
        draft: draft,
        importCustomHand: importCustomHand,
      ),
    );
  } finally {
    await draft.close();
  }
}

class _DrawingSettingsDialog extends StatefulWidget {
  const _DrawingSettingsDialog({required this.draft, this.importCustomHand});
  final VideoDrawingSettingsCubit draft;
  final Future<String?> Function()? importCustomHand;
  @override
  State<_DrawingSettingsDialog> createState() => _DrawingSettingsDialogState();
}

class _DrawingSettingsDialogState extends State<_DrawingSettingsDialog> {
  bool stale = false;
  bool importing = false;

  void apply() {
    try {
      widget.draft.apply();
      Navigator.of(context).pop();
    } on StateError {
      setState(() => stale = true);
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<VideoDrawingSettingsCubit, ProjectSettings>(
    bloc: widget.draft,
    builder: (context, settings) => PopScope<void>(
      canPop: !importing,
      child: AppDialog.alert(
        title: AppText(context.l10n.drawingHand),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SettingsInlineMenu<Entrance>(
                  label: context.l10n.entranceStyle,
                  value: settings.entrance,
                  items: [
                    for (final (i, label) in [
                      'Hand Drawn',
                      'Fade In',
                      'Pop In',
                    ].indexed)
                      DropdownMenuItem(
                        value: Entrance.values[i],
                        child: AppText(context.localizeMessage(label)),
                      ),
                  ],
                  onChanged: (v) => widget.draft.edit(entrance: v),
                ),
                VideoHandControls(
                  draft: widget.draft,
                  importing: importing,
                  setImporting: (v) => setState(() => importing = v),
                  importCustomHand: widget.importCustomHand,
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: AppText(context.l10n.animateReferenceImages),
                  subtitle: AppText(
                    context
                        .l10n
                        .offShowEachImageImmediatelyOnUseSelectedEntranceStyle,
                  ),
                  value: settings.revealRasterImages,
                  onChanged: (v) => widget.draft.edit(revealRasterImages: v),
                ),
                if (stale)
                  AppText(context.l10n.drawingSettingsChangedReopenDialog),
              ],
            ),
          ),
        ),
        actions: [
          AppButton.text(
            onPressed: importing ? null : () => Navigator.of(context).pop(),
            child: AppText(context.l10n.cancel),
          ),
          AppButton.primary(
            onPressed: stale || importing ? null : apply,
            child: AppText(context.l10n.apply),
          ),
        ],
      ),
    ),
  );
}
