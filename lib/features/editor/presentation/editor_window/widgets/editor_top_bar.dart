import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/branding/brand_logo.dart';
import '../../../../design_system/presentation/theme/header_menu_tokens.dart';
import '../../../../home/presentation/home/widgets/home_brand.dart';
import '../../../../project_files/presentation/project_save/project_save_cubit.dart';
import 'app_header.dart';

typedef EditorMenuBuilder = List<Widget> Function(bool compact, double width);

List<Widget> _menus(EditorMenuBuilder buildMenus, bool compact, double width) {
  final menus = buildMenus(compact, width);
  if (width >= HeaderMenuTokens.compactBreakpoint) return menus;
  return [
    for (final menu in menus)
      SizedBox.square(dimension: kMinInteractiveDimension, child: menu),
  ];
}

class LauncherTopBar extends StatelessWidget {
  const LauncherTopBar({super.key, required this.menuBuilder});
  final EditorMenuBuilder menuBuilder;
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final compact = box.maxWidth < HeaderMenuTokens.compactBreakpoint;
        return Material(
          elevation: 1,
          child: SizedBox(
            height: 48,
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: compact
                      ? const BrandLogo(
                          size: HeaderMenuTokens.compactWordmarkWidth,
                        )
                      : const SizedBox(width: 110, child: HomeBrand()),
                ),
                ..._menus(menuBuilder, compact, box.maxWidth),
                const Spacer(),
              ],
            ),
          ),
        );
      },
    );
  }
}

class EditorTopBar extends StatelessWidget {
  const EditorTopBar({
    super.key,
    required this.title,
    required this.menuBuilder,
    required this.commands,
    required this.saveState,
    required this.editingCamera,
  });
  final String title;
  final EditorMenuBuilder menuBuilder;
  final Map<String, VoidCallback?> commands;
  final ProjectSaveState saveState;
  final bool editingCamera;

  @override
  Widget build(BuildContext context) {
    return AppHeader(
      title: title,
      brandBuilder: (compact) => MediaQuery.sizeOf(context).width < 380
          ? const BrandLogo(size: 32, showName: false)
          : BrandLogo(
              size: compact
                  ? HeaderMenuTokens.compactWordmarkWidth
                  : HeaderMenuTokens.editorWordmarkWidth,
            ),
      menuBuilder: (compact, width) => _menus(menuBuilder, compact, width),
      actionGroups: [
        [
          HeaderAction(
            label: context.l10n.undo,
            icon: Icons.undo_rounded,
            onPressed: commands['Undo'],
          ),
          HeaderAction(
            label: context.l10n.redo,
            icon: Icons.redo_rounded,
            onPressed: commands['Redo'],
          ),
        ],
        [
          HeaderAction(
            label: context.l10n.sceneSettings,
            size: HeaderActionSize.wide,
            icon: Icons.settings_outlined,
            onPressed: commands['Scene Settings'],
          ),
          HeaderAction(
            label: context.l10n.projectSettings,
            size: HeaderActionSize.wide,
            icon: Icons.tune_rounded,
            onPressed: commands['Project Settings'],
          ),
        ],
        [
          HeaderAction(
            label: context.l10n.save,
            tooltip: saveState.saving
                ? context.l10n.savingProjectStatus
                : saveState.canUpdate
                ? context.l10n.updateProject
                : context.l10n.saveProject,
            icon: Icons.save_outlined,
            onPressed: commands['Save Project'],
          ),
          HeaderAction(
            label: context.l10n.preview,
            icon: Icons.play_arrow_rounded,
            onPressed: !editingCamera ? commands['Preview'] : null,
          ),
          HeaderAction(
            label: context.l10n.exportLabel,
            icon: Icons.file_upload_outlined,
            onPressed: !editingCamera ? commands['Export'] : null,
          ),
        ],
      ],
    );
  }
}
