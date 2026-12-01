import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../l10n/app_strings.dart';

/// Shared source/delivery facts; changing the export tab retains this context.
class ExportSummary extends StatelessWidget {
  const ExportSummary({
    super.key,
    required this.settings,
    required this.duration,
  });
  final ProjectSettings settings;
  final double duration;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 4,
    children: [
      Chip(
        avatar: const Icon(Icons.aspect_ratio, size: 16),
        label: Text(
          '${settings.outputSize.width.round()} × ${settings.outputSize.height.round()}',
          textDirection: TextDirection.ltr,
        ),
      ),
      Chip(
        label: Text(
          context.tr('{rate} fps', {'rate': settings.videoRate.label}),
        ),
      ),
      Chip(
        label: Text(
          context.tr('{time} seconds', {'time': duration.toStringAsFixed(1)}),
        ),
      ),
    ],
  );
}
