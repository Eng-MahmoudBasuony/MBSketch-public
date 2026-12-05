import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

class AppInfoLoadStatus extends StatelessWidget {
  const AppInfoLoadStatus({
    super.key,
    required this.failed,
    required this.onRetry,
  });
  final bool failed;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: failed
          ? [
              const Icon(Icons.error_outline),
              const SizedBox(height: 12),
              AppText.body(
                context.l10n.appInfoLoadFailed,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              AppButton.primary(
                onPressed: onRetry,
                child: AppText(context.l10n.retry),
              ),
            ]
          : [
              AppProgressIndicator(semanticsLabel: context.l10n.loadingAppInfo),
              const SizedBox(height: 16),
              AppText.body(
                context.l10n.loadingAppInfo,
                textAlign: TextAlign.center,
              ),
            ],
    ),
  );
}
