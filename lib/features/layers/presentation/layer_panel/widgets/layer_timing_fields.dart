import 'package:mbsketch/l10n/app_strings.dart';
import 'package:flutter/material.dart';

import '../../../../design_system/presentation/fields/numeric_field.dart';

/// Timing inputs only; the consumer owns clamping, immutable edits and history.
class LayerTimingFields extends StatelessWidget {
  const LayerTimingFields({
    super.key,
    required this.delay,
    required this.duration,
    required this.onDelayChanged,
    required this.onDurationChanged,
  });

  final double delay;
  final double duration;
  final ValueChanged<double> onDelayChanged;
  final ValueChanged<double> onDurationChanged;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: NumericField(
          key: const ValueKey('Delay (s)'),
          label: context.l10n.delayS,
          value: delay,
          onChanged: onDelayChanged,
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: NumericField(
          key: const ValueKey('Duration (s)'),
          label: context.l10n.durationS,
          value: duration,
          onChanged: onDurationChanged,
        ),
      ),
    ],
  );
}
