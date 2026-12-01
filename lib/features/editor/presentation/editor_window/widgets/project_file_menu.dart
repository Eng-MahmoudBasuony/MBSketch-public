import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/menus/app_menu.dart';
import '../../../../design_system/presentation/theme/header_menu_tokens.dart';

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
      AppMenuItem(value: 'new', child: LText(AppString.newProject)),
      AppMenuItem(value: 'open', child: LText(AppString.openProject)),
      if (isLaunched()) ...[
        AppMenuItem(
          value: 'save',
          enabled: !isSaving(),
          child: LText(
            isSaving()
                ? AppString.savingProjectStatus
                : canUpdate()
                ? AppString.updateProject
                : AppString.saveProject,
          ),
        ),
        AppMenuItem(
          value: 'saveCopy',
          enabled: !isSaving(),
          child: LText(AppString.saveNewCopy),
        ),
        AppMenuItem(value: 'close', child: LText(AppString.closeProject)),
      ],
    ],
    child: compact
        ? null
        : const Padding(
            padding: HeaderMenuTokens.labelPadding,
            child: LText(AppString.file),
          ),
  );
}
