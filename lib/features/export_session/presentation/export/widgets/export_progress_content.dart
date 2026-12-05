import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

class ExportProgressContent extends StatelessWidget {
  const ExportProgressContent({super.key, required this.progress});
  final double progress;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 12),
          Icon(Icons.movie_creation_outlined, size: 42, color: colors.primary),
          const SizedBox(height: 20),
          AppText(
            '${(progress.clamp(0, 1) * 100).round()}%',
            textDirection: TextDirection.ltr,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: AppLinearProgressIndicator(
              value: progress < 1 ? progress.clamp(0, 1) : null,
              minHeight: 8,
            ),
          ),
          const SizedBox(height: 16),
          AppText(
            progress < 1
                ? (context.l10n.renderingProjectFrames)
                : (context.l10n.finalizingExportFile),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          AppText.caption(
            context.l10n.chooseWhereSaveWhenRenderingComplete,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
