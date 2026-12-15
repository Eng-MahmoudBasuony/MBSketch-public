import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../../design_system/presentation/menus/app_menu.dart';
import '../../../../design_system/presentation/theme/header_menu_tokens.dart';

const sceneCommands = {
  'scene': 'Scene Settings',
  'sync': 'Synchronize scene with narration',
  'level': 'Unify narration loudness',
};
List<PopupMenuEntry<String>> narrationChoices(
  BuildContext context,
  bool Function(String) enabled,
) => [
  AppMenuItem(
    value: 'sync',
    enabled: enabled(sceneCommands['sync']!),
    child: AppText(context.l10n.synchronizeSceneNarration),
  ),
  AppMenuItem(
    value: 'level',
    enabled: enabled(sceneCommands['level']!),
    child: AppText(context.l10n.unifyNarrationLoudness),
  ),
];

class EditorSceneMenu extends StatelessWidget {
  const EditorSceneMenu({
    super.key,
    required this.enabled,
    required this.onSelected,
  });
  final bool Function(String) enabled;
  final ValueChanged<String> onSelected;
  @override
  Widget build(BuildContext context) => AppMenuButton<String>(
    tooltip: context.l10n.scene,
    onSelected: (value) => onSelected(value == 'settings' ? 'scene' : value),
    itemBuilder: (_) => [
      AppMenuItem(
        value: 'settings',
        enabled: enabled(sceneCommands['scene']!),
        child: AppText(context.l10n.sceneSettings),
      ),
      ...narrationChoices(context, enabled),
    ],
    child: Padding(
      padding: HeaderMenuTokens.labelPadding,
      child: AppText(context.l10n.scene),
    ),
  );
}
