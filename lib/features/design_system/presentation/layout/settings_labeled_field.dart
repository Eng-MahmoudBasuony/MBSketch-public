import 'package:flutter/material.dart';

import '../../../../l10n/app_strings.dart';
import '../typography/app_text.dart';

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
      AppText(
        context.localizeMessage(label),
        style: Theme.of(context).textTheme.labelMedium,
      ),
      const SizedBox(height: 6),
      child,
    ],
  );
}
