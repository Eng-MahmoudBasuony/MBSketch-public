import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/menus/app_menu.dart';
import '../../../../design_system/presentation/theme/header_menu_tokens.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

/// File presentation; current owner flags are read when the popup opens.
class ProjectFileMenu extends StatelessWidget {
  const ProjectFileMenu({
    super.key,
    required this.compact,
    required this.isLaunched,
    required this.isSaving,
    required this.canUpdate,
    required this.onSelected,
  });

  final bool compact;
  final ValueGetter<bool> isLaunched;
  final ValueGetter<bool> isSaving;
  final ValueGetter<bool> canUpdate;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) => AppMenuButton<String>(
    tooltip: context.l10n.file,
    icon: compact ? const Icon(Icons.folder_outlined) : null,
    onSelected: onSelected,
    itemBuilder: (_) => [
      AppMenuItem(value: 'new', child: AppText(context.l10n.newProject)),
      AppMenuItem(value: 'open', child: AppText(context.l10n.openProject)),
      if (isLaunched()) ...[
        AppMenuItem(
          value: 'save',
          enabled: !isSaving(),
          child: AppText(
            isSaving()
                ? context.l10n.savingProjectStatus
                : canUpdate()
                ? context.l10n.updateProject
                : context.l10n.saveProject,
          ),
        ),
        AppMenuItem(
          value: 'saveCopy',
          enabled: !isSaving(),
          child: AppText(context.l10n.saveNewCopy),
        ),
        AppMenuItem(value: 'close', child: AppText(context.l10n.closeProject)),
      ],
    ],
    child: compact
        ? null
        : Padding(
            padding: HeaderMenuTokens.labelPadding,
            child: AppText(context.l10n.file),
          ),
  );
}
