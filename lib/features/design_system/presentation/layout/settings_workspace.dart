import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../l10n/app_strings.dart';
import '../buttons/app_icon_button.dart';
import '../dialogs/app_dialog.dart';
import '../typography/app_text.dart';
import 'widgets/settings_workspace_chrome.dart';
import 'widgets/settings_workspace_actions.dart';
export 'settings_labeled_field.dart' show SettingsLabeledField;

/// Shared, bounded settings surface: fixed header/actions and independently
/// scrollable content. It keeps Flutter's route, focus and keyboard behavior.
abstract final class SettingsWorkspaceTokens {
  static const maxWidth = 1250.0, maxHeight = 850.0;
  static const widthFraction = .79;
  static const wideBreakpoint = 1000.0;
  static const surfaceWideBreakpoint = 1100.0;
  static const maxChromeHeightFraction = .35;
  static const radius = 14.0, gap = 24.0, fieldHeight = 42.0;
}

class SettingsWorkspace extends StatelessWidget {
  const SettingsWorkspace({
    super.key,
    required this.title,
    required this.subtitle,
    required this.body,
    required this.onClose,
    required this.onSave,
    required this.onReset,
    this.error,
  });
  final String title, subtitle;
  final String? error;
  final Widget body;
  final VoidCallback onClose, onSave, onReset;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    final viewport = MediaQuery.sizeOf(context);
    final wide =
        viewport.width >= SettingsWorkspaceTokens.surfaceWideBreakpoint;
    final width = math.min(
      SettingsWorkspaceTokens.maxWidth,
      wide
          ? viewport.width * SettingsWorkspaceTokens.widthFraction
          : viewport.width - 32,
    );
    final height = math.min(
      SettingsWorkspaceTokens.maxHeight,
      math.max(
        0.0,
        viewport.height - MediaQuery.viewInsetsOf(context).vertical - 32,
      ),
    );
    final border = colors.outlineVariant.withValues(alpha: .65);
    return Theme(
      data: theme.copyWith(
        applyElevationOverlayColor: false,
        visualDensity: VisualDensity.standard,
        textTheme: theme.textTheme.copyWith(
          bodyMedium: theme.textTheme.bodyMedium?.copyWith(fontSize: 16),
          bodySmall: theme.textTheme.bodySmall?.copyWith(fontSize: 14),
          titleSmall: theme.textTheme.titleSmall?.copyWith(fontSize: 16),
          labelMedium: theme.textTheme.labelMedium?.copyWith(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
          labelSmall: theme.textTheme.labelSmall?.copyWith(fontSize: 14),
        ),
        inputDecorationTheme: InputDecorationTheme(
          isDense: true,
          filled: true,
          fillColor: colors.surfaceContainerLow,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 12,
          ),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(9)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(9),
            borderSide: BorderSide(color: border),
          ),
        ),
      ),
      child: AppDialog.surface(
        elevation: 2,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        backgroundColor: colors.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SettingsWorkspaceTokens.radius),
          side: BorderSide(color: border),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final surfaceHeight = math.min(height, constraints.maxHeight);
            final chromeHeight =
                surfaceHeight * SettingsWorkspaceTokens.maxChromeHeightFraction;
            final compactLargeText =
                constraints.maxWidth < SettingsWorkspaceTokens.wideBreakpoint &&
                MediaQuery.textScalerOf(context).scale(24) > 24;
            return SizedBox(
              width: math.min(width, constraints.maxWidth),
              height: surfaceHeight,
              child: Column(
                children: [
                  SettingsWorkspaceChrome(
                    maxHeight: chromeHeight,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 16,
                      ),
                      child: Row(
                        crossAxisAlignment: compactLargeText
                            ? CrossAxisAlignment.start
                            : CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                AppText(
                                  context.localizeMessage(title),
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 24,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                AppText(
                                  context.localizeMessage(subtitle),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontSize: 14,
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          AppIconButton(
                            tooltip: context.l10n.close,
                            onPressed: onClose,
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Divider(height: 1, color: border),
                  if (error != null)
                    SettingsWorkspaceChrome(
                      maxHeight: surfaceHeight * .2,
                      child: Semantics(
                        liveRegion: true,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                          child: AppText(
                            context.localizeMessage(error!),
                            style: TextStyle(color: colors.error),
                          ),
                        ),
                      ),
                    ),
                  Expanded(child: body),
                  Divider(height: 1, color: border),
                  SettingsWorkspaceChrome(
                    maxHeight: chromeHeight,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      child: SettingsWorkspaceActions(
                        onClose: onClose,
                        onSave: onSave,
                        onReset: onReset,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
