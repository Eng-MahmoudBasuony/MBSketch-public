import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';
import '../../../../l10n/app_strings.dart';
import '../../../hand_settings/presentation/hand_picker/hand_gallery.dart';
import '../../../hand_settings/presentation/hand_picker/widgets/custom_hand_alignment.dart';
import '../../../hand_settings/presentation/hand_picker/widgets/hand_selection_card.dart';
import '../../../project_settings/presentation/project_settings/widgets/project_video_form.dart';
import '../../application/video_document_cubit.dart';
import 'video_drawing_settings_cubit.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../design_system/presentation/typography/app_text.dart';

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
  bool importFailed = false;

  Future<void> importHand() async {
    if (importing) return;
    setState(() {
      importing = true;
      importFailed = false;
    });
    try {
      final encoded = await widget.importCustomHand!();
      if (mounted && encoded != null) {
        widget.draft.edit(hand: 5, customHand: encoded);
      }
    } catch (_) {
      if (mounted) setState(() => importFailed = true);
    } finally {
      if (mounted) setState(() => importing = false);
    }
  }

  Future<void> chooseHand() async {
    final settings = widget.draft.state;
    final hand = await showDialog<int>(
      context: context,
      builder: (_) =>
          HandGallery(selected: settings.hand, customHand: settings.customHand),
    );
    if (!mounted || hand == null) return;
    // The shared gallery can offer importing a custom image; selecting it alone
    // cannot create one. Preserve the existing choice until a valid asset exists.
    if (hand == 5 && settings.customHand == null) return;
    widget.draft.edit(hand: hand);
  }

  Future<void> calibrateHand() async {
    final previous = widget.draft.state.customHandPlacement;
    final accepted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _HandAlignmentDialog(draft: widget.draft),
    );
    if (mounted && accepted != true) {
      widget.draft.edit(customHandPlacement: previous);
    }
  }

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
                BlocSelector<
                  VideoDrawingSettingsCubit,
                  ProjectSettings,
                  (int, String?)
                >(
                  bloc: widget.draft,
                  selector: (state) => (state.hand, state.customHand),
                  builder: (_, selection) => HandSelectionCard(
                    hand: selection.$1,
                    customHand: selection.$2,
                    onTap: () {
                      if (!importing) chooseHand();
                    },
                  ),
                ),
                if (widget.importCustomHand != null)
                  AppButton.secondaryIcon(
                    onPressed: importing ? null : importHand,
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    label: AppText(context.l10n.importCustomHandPng),
                  ),
                if (settings.hand == 5 && settings.customHand != null)
                  AppButton.secondaryIcon(
                    onPressed: importing ? null : calibrateHand,
                    icon: const Icon(Icons.my_location),
                    label: AppText(context.l10n.adjustImportedHand),
                  ),
                if (importing) const AppLinearProgressIndicator(),
                if (importFailed)
                  AppText(
                    context.l10n.couldNotImportDrawingHandChooseValidPngImage,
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

/// Borrows the settings draft; document history remains owned by its Apply.
class _HandAlignmentDialog extends StatefulWidget {
  const _HandAlignmentDialog({required this.draft});
  final VideoDrawingSettingsCubit draft;
  @override
  State<_HandAlignmentDialog> createState() => _HandAlignmentDialogState();
}

class _HandAlignmentDialogState extends State<_HandAlignmentDialog> {
  bool valid = true;
  @override
  Widget build(BuildContext context) => AppDialog.alert(
    title: AppText(context.l10n.adjustImportedHand),
    content: SizedBox(
      width: 460,
      height: 400,
      child: SingleChildScrollView(
        child: BlocBuilder<VideoDrawingSettingsCubit, ProjectSettings>(
          bloc: widget.draft,
          builder: (_, settings) => CustomHandAlignment(
            encodedImage: settings.customHand!,
            value: settings.customHandPlacement,
            onChanged: (value) => widget.draft.edit(customHandPlacement: value),
            onValidityChanged: (next) {
              if (mounted && next != valid) {
                setState(() => valid = next);
              }
            },
          ),
        ),
      ),
    ),
    actions: [
      AppButton.text(
        onPressed: () => Navigator.of(context).pop(false),
        child: AppText(context.l10n.cancel),
      ),
      AppButton.primary(
        onPressed: valid ? () => Navigator.of(context).pop(true) : null,
        child: AppText(context.l10n.apply),
      ),
    ],
  );
}
