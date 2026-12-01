import '../../../../design_system/presentation/menus/app_menu.dart';
import '../../../../../l10n/app_strings.dart';

import 'package:flutter/material.dart';

/// Shared library actions; mutations remain owned by LibraryCubit.
class LibraryItemMenu extends StatelessWidget {
  const LibraryItemMenu({
    super.key,
    required this.name,
    required this.onRename,
    required this.onDelete,
  });
  final String name;
  final Future<void> Function(String) onRename;
  final Future<void> Function() onDelete;

  @override
  Widget build(BuildContext context) => AppMenuButton<String>(
    tooltip: context.l10n.manage(name),
    onSelected: (action) async {
      if (action == 'delete') {
        await onDelete();
      } else {
        final value = await showDialog<String>(
          context: context,
          builder: (_) => _RenameDialog(name: name),
        );
        if (value != null && value != name) await onRename(value);
      }
    },
    itemBuilder: (_) => [
      AppMenuItem(value: 'rename', child: LText(AppString.rename)),
      AppMenuItem(value: 'delete', child: LText(AppString.delete)),
    ],
  );
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.name});
  final String name;
  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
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
  Widget build(BuildContext context) => AlertDialog(
    title: const LText(AppString.renameLibraryItem),
    content: Form(
      key: form,
      child: TextFormField(
        controller: controller,
        autofocus: true,
        decoration: InputDecoration(labelText: context.l10n.name),
        validator: (value) =>
            (value ?? '').trim().isEmpty ? context.l10n.enterName : null,
        onFieldSubmitted: (_) => save(),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const LText(AppString.cancel),
      ),
      FilledButton(onPressed: save, child: const LText(AppString.save)),
    ],
  );
}
