import 'package:flutter/material.dart';

import '../../../../l10n/app_strings.dart';
import '../menus/app_menu.dart';
import '../fields/numeric_field.dart';
import '../typography/app_text.dart';

Widget settingsNumberField(
  String label,
  double value,
  ValueChanged<double> onChanged,
) => NumericField(
  key: ValueKey(label),
  label: label,
  value: value,
  onChanged: onChanged,
);

class SettingsIndexedChoice extends StatelessWidget {
  const SettingsIndexedChoice(
    this.title,
    this.selected,
    this.values,
    this.onChanged, {
    super.key,
  });

  final String title;
  final int selected;
  final List<String> values;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: AppMenuField<int>(
      initialValue: selected,
      decoration: InputDecoration(labelText: context.localizeMessage(title)),
      items: [
        for (final (index, value) in values.indexed)
          DropdownMenuItem(
            value: index,
            child: AppText(
              context.localizeMessage(value),
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: (value) {
        if (value != null) onChanged(value);
      },
    ),
  );
}
