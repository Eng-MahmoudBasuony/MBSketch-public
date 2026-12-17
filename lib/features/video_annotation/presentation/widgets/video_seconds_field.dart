import 'package:flutter/material.dart';

import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/fields/numeric_field.dart';
import '../../domain/annotation_timing.dart';

/// A validated duration editor. Invalid partial input stays in the buffer.
class VideoSecondsField extends StatelessWidget {
  const VideoSecondsField({
    super.key,
    required this.label,
    required this.value,
    required this.changed,
    required this.onValidityChanged,
    this.positive = false,
    this.enabled = true,
  });
  final String label;
  final Duration value;
  final bool positive, enabled;
  final ValueChanged<Duration> changed;
  final ValueChanged<bool> onValidityChanged;
  Duration? _duration(double? seconds) =>
      AnnotationTiming.durationFromSeconds(seconds, positive: positive);
  @override
  Widget build(BuildContext context) => NumericField(
    label: label,
    enabled: enabled,
    value: value.inMicroseconds / Duration.microsecondsPerSecond,
    validator: (text) => _duration(double.tryParse(text ?? '')) != null
        ? null
        : positive
        ? context.l10n.enterPositiveDrawingDuration
        : context.l10n.enterNonNegativeDuration,
    onValidityChanged: onValidityChanged,
    onChanged: (seconds) {
      final duration = _duration(seconds);
      if (duration != null) changed(duration);
    },
  );
}
