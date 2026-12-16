import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/menus/app_menu.dart';
import '../../../../design_system/presentation/theme/header_menu_tokens.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

/// Explicit layout variants for short and longer command labels.
enum HeaderActionSize { standard, wide }

/// An intent supplied by its owner. The header owns no document or resources.
@immutable
class HeaderAction {
  const HeaderAction({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.size = HeaderActionSize.standard,
  });
  final String label;
  final String? tooltip;
  final HeaderActionSize size;
  final IconData icon;
  final VoidCallback? onPressed;
}

/// Slot composition keeps menus and command ownership outside presentation.
/// Directionality mirrors the same layout; compact mode retains every action.
class AppHeader extends StatelessWidget {
  const AppHeader({
    super.key,
    required this.title,
    required this.brandBuilder,
    required this.menuBuilder,
    required this.actionGroups,
  });
  final String title;
  final Widget Function(bool compact) brandBuilder;
  final List<Widget> Function(bool compact, double availableWidth) menuBuilder;
  final List<List<HeaderAction>> actionGroups;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final compact = HeaderMenuTokens.usesCompactEditor(
        box.maxWidth,
        MediaQuery.textScalerOf(context).scale(1),
      );
      final colors = Theme.of(context).colorScheme;
      return Material(
        elevation: 1,
        child: SizedBox(
          height: compact
              ? HeaderMenuTokens.editorCompactHeight
              : HeaderMenuTokens.editorExpandedHeight,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                brandBuilder(compact),
                const SizedBox(width: 8),
                ...menuBuilder(compact, box.maxWidth),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Tooltip(
                      message: title,
                      child: AppText(
                        title,
                        maxLines: 1,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                  ),
                ),
                if (compact)
                  SizedBox.square(
                    dimension: kMinInteractiveDimension,
                    child: AppMenuButton<HeaderAction>(
                      tooltip: context.l10n.headerActions,
                      icon: const Icon(Icons.more_horiz_rounded),
                      onSelected: (action) => action.onPressed?.call(),
                      itemBuilder: (_) => [
                        for (final (index, group) in actionGroups.indexed) ...[
                          if (index > 0) const PopupMenuDivider(),
                          for (final action in group)
                            PopupMenuItem<HeaderAction>(
                              value: action,
                              enabled: action.onPressed != null,
                              child: Row(
                                children: [
                                  Icon(action.icon, size: 20),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: AppText(
                                      context.localizeMessage(action.label),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ],
                    ),
                  )
                else
                  for (final (index, group) in actionGroups.indexed) ...[
                    if (index > 0)
                      const SizedBox(width: HeaderMenuTokens.groupGap),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.onSurface.withValues(alpha: .035),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: colors.onSurface.withValues(alpha: .08),
                        ),
                      ),
                      child: Row(
                        textDirection: TextDirection.ltr,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final action in group)
                            _HeaderActionButton(action: action),
                        ],
                      ),
                    ),
                  ],
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _HeaderActionButton extends StatelessWidget {
  const _HeaderActionButton({required this.action});
  final HeaderAction action;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: action.size == HeaderActionSize.wide
        ? HeaderMenuTokens.settingsActionWidth
        : HeaderMenuTokens.actionWidth,
    height: HeaderMenuTokens.actionHeight,
    child: Tooltip(
      message: context.localizeMessage(action.tooltip ?? action.label),
      child: AppButton.text(
        onPressed: action.onPressed,
        style: TextButton.styleFrom(
          foregroundColor: Theme.of(context).colorScheme.onSurface,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(action.icon, size: HeaderMenuTokens.actionIconSize),
            const SizedBox(height: HeaderMenuTokens.actionLabelGap),
            AppText(
              context.localizeMessage(action.label),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                letterSpacing: HeaderMenuTokens.actionLabelTracking,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
