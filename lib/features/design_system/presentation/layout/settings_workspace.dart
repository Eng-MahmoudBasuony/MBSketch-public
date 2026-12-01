import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../l10n/app_strings.dart';

/// Shared, bounded settings surface: fixed header/actions and independently
/// scrollable content. It keeps Flutter's route, focus and keyboard behavior.
abstract final class SettingsWorkspaceTokens {
  static const maxWidth = 1250.0, maxHeight = 850.0;
  static const widthFraction = .79;
  static const wideBreakpoint = 1000.0;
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
    final wide = viewport.width >= 1100;
    final width = math.min(
      SettingsWorkspaceTokens.maxWidth,
      wide
          ? viewport.width * SettingsWorkspaceTokens.widthFraction
          : viewport.width - 32,
    );
    final height = math.min(
      SettingsWorkspaceTokens.maxHeight,
      viewport.height - 32,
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
      child: Dialog(
        elevation: 2,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        backgroundColor: colors.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SettingsWorkspaceTokens.radius),
          side: BorderSide(color: border),
        ),
        child: SizedBox(
          width: width,
          height: height,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 16,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.localizeMessage(title),
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                              fontSize: 24,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            context.localizeMessage(subtitle),
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 14,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: context.l10n.close,
                      onPressed: onClose,
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: border),
              if (error != null)
                Semantics(
                  liveRegion: true,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                    child: Text(
                      context.localizeMessage(error!),
                      style: TextStyle(color: colors.error),
                    ),
                  ),
                ),
              Expanded(child: body),
              Divider(height: 1, color: border),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: _WorkspaceActions(
                  onClose: onClose,
                  onSave: onSave,
                  onReset: onReset,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A visible label remains outside the control, matching desktop form scanning.
class SettingsLabeledField extends StatelessWidget {
  const SettingsLabeledField({
    super.key,
    required this.label,
    required this.child,
  });
  final String label;
  final Widget child;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        context.localizeMessage(label),
        style: Theme.of(context).textTheme.labelMedium,
      ),
      const SizedBox(height: 6),
      child,
    ],
  );
}

class _WorkspaceActions extends StatelessWidget {
  const _WorkspaceActions({
    required this.onClose,
    required this.onSave,
    required this.onReset,
  });
  final VoidCallback onClose, onSave, onReset;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final compact = box.maxWidth < 520;
      final buttons = <Widget>[
        FilledButton(
          onPressed: onSave,
          style: FilledButton.styleFrom(
            minimumSize: Size(compact ? 136 : 175, 44),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(9),
            ),
          ),
          child: const LText(AppString.saveChanges),
        ),
        const SizedBox(width: 12),
        OutlinedButton(
          onPressed: onClose,
          style: OutlinedButton.styleFrom(
            minimumSize: Size(compact ? 88 : 120, 44),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(9),
            ),
          ),
          child: const LText(AppString.cancel),
        ),
      ];
      final reset = TextButton(
        onPressed: onReset,
        child: const LText(AppString.restoreDefaults),
      );
      return compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: buttons[0]),
                    buttons[1],
                    buttons[2],
                  ],
                ),
                Align(alignment: AlignmentDirectional.centerEnd, child: reset),
              ],
            )
          : Row(children: [...buttons, const Spacer(), reset]);
    },
  );
}
