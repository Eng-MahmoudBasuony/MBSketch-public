import 'package:flutter/material.dart';

import '../../../../l10n/app_strings.dart';
import '../fields/numeric_field.dart';

class TimingField extends StatelessWidget {
  const TimingField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 86400,
    this.enabled = true,
  });
  final String label;
  final double value, min, max;
  final ValueChanged<double> onChanged;
  final bool enabled;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: NumericField(
      enabled: enabled,
      label: label,
      value: value,
      validator: (text) {
        final v = double.tryParse(text ?? '');
        return v != null && v.isFinite && v >= min && v <= max
            ? null
            : context.tr('Enter a valid time.');
      },
      onChanged: (v) {
        if (v >= min && v <= max) onChanged(v);
      },
    ),
  );
}
