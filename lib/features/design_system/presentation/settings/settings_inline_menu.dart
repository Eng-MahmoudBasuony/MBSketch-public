import 'package:flutter/material.dart';

import '../../../../l10n/app_strings.dart';
import '../menus/app_menu.dart';
import '../typography/app_text.dart';

/// Shared field for video and audio settings; menu focus/accessibility stays
/// with the existing AppMenuField rather than a custom popup implementation.
class SettingsInlineMenu<T> extends StatelessWidget {
  const SettingsInlineMenu({
    super.key,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    this.labelWidth = 110,
  });
  final double labelWidth;
  final String label;
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T> onChanged;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(
        width: labelWidth,
        child: AppText(
          context.localizeMessage(label),
          style: Theme.of(context).textTheme.labelMedium,
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: AppMenuField<T>(
          initialValue: value,
          items: items,
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
          decoration: const InputDecoration(),
        ),
      ),
    ],
  );
}
