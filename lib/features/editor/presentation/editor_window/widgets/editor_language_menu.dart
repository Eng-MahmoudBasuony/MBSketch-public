import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../../design_system/presentation/menus/app_menu.dart';

List<PopupMenuEntry<String>> languageChoices(String code) => [
  AppMenuItem(
    value: 'en',
    selected: code == 'en',
    child: const AppText('English'),
  ),
  AppMenuItem(
    value: 'ar',
    selected: code == 'ar',
    child: const AppText('العربية'),
  ),
];

class EditorLanguageMenu extends StatelessWidget {
  const EditorLanguageMenu({
    super.key,
    required this.code,
    required this.onSelected,
  });
  final ValueGetter<String> code;
  final ValueChanged<String> onSelected;
  @override
  Widget build(BuildContext context) => AppMenuButton<String>(
    tooltip: context.l10n.language,
    icon: const Icon(Icons.language),
    onSelected: onSelected,
    itemBuilder: (_) => languageChoices(code()),
  );
}
