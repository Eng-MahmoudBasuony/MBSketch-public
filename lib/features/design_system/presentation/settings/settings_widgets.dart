import 'package:flutter/material.dart';

import '../../../../l10n/app_strings.dart';
import '../fields/numeric_field.dart';
import '../buttons/app_icon_button.dart';
import '../dialogs/app_dialog.dart';
import '../typography/app_text.dart';

class SettingsSection extends StatelessWidget {
  const SettingsSection(this.label, {super.key});
  final String label;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 12),
    child: Row(
      children: [
        AppText(
          context.localizeMessage(label),
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Divider(color: Theme.of(context).colorScheme.outlineVariant),
        ),
      ],
    ),
  );
}

class StrokeWidthField extends StatelessWidget {
  const StrokeWidthField({
    super.key,
    required this.value,
    required this.onChanged,
  });
  final double value;
  final ValueChanged<double> onChanged;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: NumericField(
          label: context.l10n.strokeWidth,
          value: value,
          onChanged: (v) => onChanged(v < .1 ? .1 : v),
        ),
      ),
      const SizedBox(width: 8),
      AppIconButton.outlined(
        tooltip: context.l10n.decreaseStrokeWidth,
        onPressed: value > .1
            ? () => onChanged((value - .1).clamp(.1, double.infinity))
            : null,
        icon: const Icon(Icons.remove_rounded),
      ),
      const SizedBox(width: 4),
      AppIconButton.outlined(
        tooltip: context.l10n.increaseStrokeWidth,
        onPressed: () => onChanged(value + .1),
        icon: const Icon(Icons.add_rounded),
      ),
    ],
  );
}

class SettingsDialog extends StatelessWidget {
  const SettingsDialog({
    super.key,
    required this.title,
    required this.content,
    required this.actions,
  });
  final Widget title, content;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: theme.colorScheme.onSurface.withValues(alpha: .035),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 16,
          ),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
        ),
      ),
      child: AppDialog.alert(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        contentPadding: const EdgeInsets.symmetric(horizontal: 24),
        actionsPadding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
        title: title,
        content: content,
        actions: actions,
      ),
    );
  }
}

class SettingsAction extends StatelessWidget {
  const SettingsAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: colors.primary.withValues(alpha: .06),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: colors.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 4,
          ),
          leading: Icon(icon, color: colors.primary),
          title: AppText(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(fontWeight: FontWeight.w500),
          ),
          trailing: Icon(
            Directionality.of(context) == TextDirection.rtl
                ? Icons.chevron_left_rounded
                : Icons.chevron_right_rounded,
          ),
          onTap: onTap,
        ),
      ),
    );
  }
}
