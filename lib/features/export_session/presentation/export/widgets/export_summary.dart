import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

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
        label: AppText(
          '${settings.outputSize.width.round()} × ${settings.outputSize.height.round()}',
          textDirection: TextDirection.ltr,
        ),
      ),
      Chip(label: AppText(context.l10n.fps(settings.videoRate.label))),
      Chip(label: AppText(context.l10n.seconds(duration.toStringAsFixed(1)))),
    ],
  );
}
