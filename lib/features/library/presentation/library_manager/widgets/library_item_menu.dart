import '../../../../design_system/presentation/menus/app_menu.dart';
import '../../../../../l10n/app_strings.dart';

import 'package:flutter/material.dart';

import '../../../../design_system/presentation/typography/app_text.dart';
import 'library_rename_dialog.dart';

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
          builder: (_) => LibraryRenameDialog(name: name),
        );
        if (value != null && value != name) await onRename(value);
      }
    },
    itemBuilder: (_) => [
      AppMenuItem(value: 'rename', child: AppText(context.l10n.rename)),
      AppMenuItem(value: 'delete', child: AppText(context.l10n.delete)),
    ],
  );
}
