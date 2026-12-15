import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../../design_system/presentation/menus/app_menu.dart';
import '../../../../design_system/presentation/theme/header_menu_tokens.dart';

class EditorHelpMenu extends StatelessWidget {
  const EditorHelpMenu({
    super.key,
    required this.compact,
    required this.onSelected,
  });
  final bool compact;
  final ValueChanged<bool> onSelected;
  @override
  Widget build(BuildContext context) => AppMenuButton<bool>(
    tooltip: context.l10n.help,
    icon: compact ? const Icon(Icons.help_outline) : null,
    onSelected: onSelected,
    itemBuilder: (_) => [
      AppMenuItem(value: false, child: AppText(context.l10n.aboutMbsketch)),
      AppMenuItem(value: true, child: AppText(context.l10n.whatSNew)),
    ],
    child: compact
        ? null
        : Padding(
            padding: HeaderMenuTokens.labelPadding,
            child: AppText(context.l10n.help),
          ),
  );
}
