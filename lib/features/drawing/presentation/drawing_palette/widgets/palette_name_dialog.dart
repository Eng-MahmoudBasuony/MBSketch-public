import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../domain/sessions/drawing_palettes_cubit.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../../design_system/presentation/fields/app_text_field.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

class PaletteNameDialog extends StatefulWidget {
  const PaletteNameDialog({super.key, required this.cubit});
  final DrawingPalettesCubit cubit;
  @override
  State<PaletteNameDialog> createState() => _PaletteNameDialogState();
}

class _PaletteNameDialogState extends State<PaletteNameDialog> {
  final name = TextEditingController();
  PaletteNameIssue? error;
  void submit() {
    final validation = widget.cubit.validateName(name.text);
    switch (validation.issue) {
      case PaletteNameIssue.invalid:
      case PaletteNameIssue.duplicate:
        setState(() => error = validation.issue);
      case PaletteNameIssue.unavailable:
      case PaletteNameIssue.full:
        return;
      case null:
        Navigator.pop(context, validation.name);
    }
  }

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppDialog.alert(
    title: AppText(context.l10n.savePalette),
    content: SizedBox(
      width: 280,
      child: AppTextField(
        key: const ValueKey('palette-name'),
        controller: name,
        autofocus: true,
        maxLength: DrawingPalette.nameLimit,
        decoration: InputDecoration(
          labelText: context.l10n.paletteName,
          errorText: switch (error) {
            PaletteNameIssue.invalid =>
              context.l10n.enterPaletteNameUp40Characters,
            PaletteNameIssue.duplicate => context.l10n.paletteNameAlreadyExists,
            _ => null,
          },
        ),
        onSubmitted: (_) => submit(),
        onChanged: (_) {
          if (error != null) setState(() => error = null);
        },
      ),
    ),
    actions: [
      AppButton.text(
        onPressed: () => Navigator.pop(context),
        child: AppText(context.l10n.cancel),
      ),
      AppButton.primary(onPressed: submit, child: AppText(context.l10n.save)),
    ],
  );
}
