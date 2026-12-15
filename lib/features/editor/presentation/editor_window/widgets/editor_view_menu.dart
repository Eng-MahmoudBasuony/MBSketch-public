import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../../design_system/presentation/menus/app_menu.dart';
import '../../../../design_system/presentation/theme/header_menu_tokens.dart';
import '../../../../appearance/presentation/appearance/appearance_cubit.dart'
    show AppearancePalette;

class EditorViewMenu extends StatelessWidget {
  const EditorViewMenu({
    super.key,
    required this.compact,
    required this.themeMode,
    required this.palette,
    required this.onTheme,
    required this.onPalette,
    required this.soundEnabled,
    required this.onToggleSound,
  });
  final bool compact;
  final ThemeMode themeMode;
  final AppearancePalette palette;
  final ValueChanged<ThemeMode> onTheme;
  final ValueChanged<AppearancePalette>? onPalette;
  final ValueGetter<bool> soundEnabled;
  final VoidCallback onToggleSound;
  @override
  Widget build(BuildContext context) => AppMenuButton<Object>(
    tooltip: context.l10n.view,
    onSelected: (value) {
      if (value == 'startupSound') {
        onToggleSound();
      } else if (value is ThemeMode) {
        onTheme(value);
      } else if (value is AppearancePalette) {
        onPalette?.call(value);
      }
    },
    itemBuilder: (_) => [
      AppMenuItem<Object>(
        value: 'startupSound',
        selected: soundEnabled(),
        child: AppText(context.l10n.startupSound),
      ),
      for (final m in ThemeMode.values)
        AppMenuItem(
          value: m,
          selected: themeMode == m,
          child: AppText(context.localizeMessage(m.name)),
        ),
      const PopupMenuDivider(),
      for (final palette in AppearancePalette.values)
        AppMenuItem<Object>(
          value: palette,
          enabled: onPalette != null,
          selected: palette == palette,
          child: AppText(
            palette == AppearancePalette.reference
                ? context.l10n.referencePalette
                : context.l10n.classicPalette,
          ),
        ),
    ],
    icon: compact ? const Icon(Icons.palette_outlined) : null,
    child: compact
        ? null
        : Padding(
            padding: HeaderMenuTokens.labelPadding,
            child: AppText(context.l10n.view),
          ),
  );
}
