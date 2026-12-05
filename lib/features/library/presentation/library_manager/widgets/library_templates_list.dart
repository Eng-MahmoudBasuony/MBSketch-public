import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../data/built_in_templates.dart';
import '../../../../../l10n/app_strings.dart';
import 'library_item_menu.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

/// Template-list presentation; application, persistence and history stay owned
/// by the caller. Existing shared menus retain their local dialog ownership.
class LibraryTemplatesList extends StatelessWidget {
  const LibraryTemplatesList({
    super.key,
    required this.filter,
    required this.templates,
    required this.onAddBuiltIn,
    required this.onAddSaved,
    required this.onRenameSaved,
    required this.onDeleteSaved,
  });

  final String filter;
  final List<Scene> templates;
  final Future<void> Function(String) onAddBuiltIn;
  final ValueChanged<Scene> onAddSaved;
  final Future<void> Function(Scene, String) onRenameSaved;
  final Future<void> Function(Scene) onDeleteSaved;

  @override
  Widget build(BuildContext context) => ListView(
    children: [
      for (final name in BuiltInTemplates.names.where(
        (name) =>
            name.toLowerCase().contains(filter) ||
            context.localizeMessage(name).toLowerCase().contains(filter),
      ))
        ListTile(
          leading: const Icon(Icons.dashboard),
          title: AppText(context.localizeMessage(name)),
          onTap: () => onAddBuiltIn(name),
        ),
      for (final template in templates.where(
        (item) => item.name.toLowerCase().contains(filter),
      ))
        ListTile(
          leading: const Icon(Icons.bookmark),
          title: AppText(template.name),
          onTap: () => onAddSaved(template),
          trailing: LibraryItemMenu(
            name: template.name,
            onRename: (name) => onRenameSaved(template, name),
            onDelete: () => onDeleteSaved(template),
          ),
        ),
    ],
  );
}
