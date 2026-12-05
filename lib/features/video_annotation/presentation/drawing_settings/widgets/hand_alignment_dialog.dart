import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../hand_settings/presentation/hand_picker/widgets/custom_hand_alignment.dart';
import '../video_drawing_settings_cubit.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

/// Borrows the settings draft; document history remains owned by its Apply.
class HandAlignmentDialog extends StatefulWidget {
  const HandAlignmentDialog({super.key, required this.draft});
  final VideoDrawingSettingsCubit draft;
  @override
  State<HandAlignmentDialog> createState() => _HandAlignmentDialogState();
}

class _HandAlignmentDialogState extends State<HandAlignmentDialog> {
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
