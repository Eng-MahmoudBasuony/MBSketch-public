import 'package:flutter/material.dart';

import '../../../../design_system/presentation/typography/app_text.dart';

class LevelingStepHeading extends StatelessWidget {
  const LevelingStepHeading({
    super.key,
    required this.number,
    required this.title,
    required this.detail,
  });
  final int number;
  final String title, detail;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      CircleAvatar(
        radius: 14,
        backgroundColor: Theme.of(context).colorScheme.primaryContainer,
        foregroundColor: Theme.of(context).colorScheme.onPrimaryContainer,
        child: AppText.label('$number'),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppText.title(title),
            const SizedBox(height: 4),
            AppText(
              detail,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}
