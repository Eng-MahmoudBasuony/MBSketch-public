import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../../image_elements/domain/use_cases/svg_batch_import.dart';

class SvgBatchResultDialog extends StatelessWidget {
  const SvgBatchResultDialog({
    super.key,
    required this.result,
    required this.summary,
  });
  final SvgBatchResult result;
  final String summary;
  @override
  Widget build(BuildContext ctx) => AppDialog.alert(
    title: AppText(ctx.l10n.svgImportResults),
    content: SizedBox(
      width: 440,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppText(summary),
            if (result.failed.isNotEmpty) ...[
              const SizedBox(height: 12),
              AppText(ctx.l10n.couldNotImportFiles),
              for (final name in result.failed) AppText(name),
            ],
            if (result.warnings.isNotEmpty) ...[
              const SizedBox(height: 12),
              AppText(ctx.l10n.previewGraphicsBeforeExporting),
              for (final name in result.warnings) AppText(name),
            ],
          ],
        ),
      ),
    ),
    actions: [
      AppButton.text(
        onPressed: () => Navigator.pop(ctx),
        child: AppText(ctx.l10n.close),
      ),
    ],
  );
}
