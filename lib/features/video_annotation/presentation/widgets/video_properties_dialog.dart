import 'package:flutter/material.dart';

import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/typography/app_text.dart';

class VideoPropertiesDialog extends StatelessWidget {
  const VideoPropertiesDialog({
    super.key,
    required this.title,
    required this.children,
    required this.stale,
    required this.onApply,
    this.footer,
  });
  final String title;
  final List<Widget> children;
  final bool stale;
  final VoidCallback? onApply;
  final Widget? footer;
  @override
  Widget build(BuildContext context) => AppDialog.alert(
    title: AppText(title),
    content: SizedBox(
      width: 460,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ...children,
            if (stale)
              AppText(
                context.l10n.annotationVideoChangedReopenProperties,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ?footer,
          ],
        ),
      ),
    ),
    actions: [
      AppButton.text(
        onPressed: () => Navigator.of(context).pop(),
        child: AppText(context.l10n.cancel),
      ),
      AppButton.primary(
        onPressed: stale ? null : onApply,
        child: AppText(context.l10n.apply),
      ),
    ],
  );
}
