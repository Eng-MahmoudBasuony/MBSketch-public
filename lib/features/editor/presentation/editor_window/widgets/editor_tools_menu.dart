import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../../design_system/presentation/menus/app_menu.dart';
import '../../../../design_system/presentation/theme/header_menu_tokens.dart';
import 'editor_language_menu.dart';
import 'editor_scene_menu.dart';

class EditorToolsMenu extends StatelessWidget {
  const EditorToolsMenu({
    super.key,
    this.mcpRunning,
    required this.compact,
    required this.onSelected,
    required this.enabled,
    required this.snapping,
    required this.editingCamera,
    required this.language,
  });
  final bool? mcpRunning;
  final bool compact;
  final ValueChanged<String> onSelected;
  final bool Function(String) enabled;
  final ValueGetter<bool> snapping, editingCamera;
  final ValueGetter<String> language;
  @override
  Widget build(BuildContext context) => AppMenuButton<String>(
    tooltip: context.l10n.tools,
    icon: compact
        ? Icon(mcpRunning == true ? Icons.link : Icons.tune_rounded)
        : null,
    onSelected: onSelected,
    itemBuilder: (_) => [
      ...languageChoices(language()),
      const PopupMenuDivider(),
      if (mcpRunning != null)
        AppMenuItem(
          value: 'mcp',
          selected: mcpRunning!,
          child: AppText(
            mcpRunning! ? context.l10n.mcpRunning : context.l10n.mcpServer,
          ),
        ),
      if (!kIsWeb)
        AppMenuItem(
          value: 'studio',
          child: AppText(context.l10n.visualReferenceStudio),
        ),
      if (!kIsWeb)
        AppMenuItem(
          value: 'director',
          enabled: enabled('Save Project') && !editingCamera(),
          child: AppText(context.l10n.videoDirector),
        ),
      AppMenuItem(
        value: 'snap',
        selected: snapping(),
        child: AppText(
          snapping()
              ? context.l10n.disableSnapping
              : context.l10n.enableSnapping,
        ),
      ),
      AppMenuItem(
        value: 'project',
        enabled: enabled('Project Settings'),
        child: AppText(context.l10n.projectSettings),
      ),
      AppMenuItem(
        value: 'scene',
        enabled: enabled('Scene Settings'),
        child: AppText(context.l10n.sceneSettings),
      ),
      if (compact) ...[
        ...narrationChoices(context, enabled),
        const PopupMenuDivider(),
        AppMenuItem(value: 'about', child: AppText(context.l10n.aboutMbsketch)),
        AppMenuItem(value: 'history', child: AppText(context.l10n.whatSNew)),
      ],
    ],
    child: compact
        ? null
        : Padding(
            padding: HeaderMenuTokens.labelPadding,
            child: AppText(
              mcpRunning == true ? context.l10n.mcpTools : context.l10n.tools,
            ),
          ),
  );
}
