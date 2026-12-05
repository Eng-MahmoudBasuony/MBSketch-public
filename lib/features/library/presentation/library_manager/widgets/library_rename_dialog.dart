import '../../../../../l10n/app_strings.dart';

import 'package:flutter/material.dart';

import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../../design_system/presentation/fields/app_text_field.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

class LibraryRenameDialog extends StatefulWidget {
  const LibraryRenameDialog({super.key, required this.name});
  final String name;
  @override
  State<LibraryRenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<LibraryRenameDialog> {
  late final controller = TextEditingController(text: widget.name);
  final form = GlobalKey<FormState>();
  void save() {
    if (form.currentState!.validate()) {
      Navigator.of(context).pop(controller.text.trim());
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppDialog.alert(
    title: AppText(context.l10n.renameLibraryItem),
    content: Form(
      key: form,
      child: AppTextField.form(
        controller: controller,
        autofocus: true,
        decoration: InputDecoration(labelText: context.l10n.name),
        validator: (value) =>
            (value ?? '').trim().isEmpty ? context.l10n.enterName : null,
        onFieldSubmitted: (_) => save(),
      ),
    ),
    actions: [
      AppButton.text(
        onPressed: () => Navigator.of(context).pop(),
        child: AppText(context.l10n.cancel),
      ),
      AppButton.primary(onPressed: save, child: AppText(context.l10n.save)),
    ],
  );
}
