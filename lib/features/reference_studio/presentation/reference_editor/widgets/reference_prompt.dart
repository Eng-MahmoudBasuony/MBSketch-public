import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../../design_system/presentation/fields/app_text_field.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

Future<String?> showReferencePrompt(BuildContext context, String title) {
  var text = '';
  return showDialog<String>(
    context: context,
    builder: (ctx) => AppDialog.alert(
      title: AppText(title),
      content: AppTextField(
        onChanged: (value) => text = value,
        autofocus: true,
        maxLines: 3,
        maxLength: 1000,
      ),
      actions: [
        AppButton.text(
          onPressed: () => Navigator.pop(ctx),
          child: AppText(ctx.l10n.cancel),
        ),
        AppButton.primary(
          onPressed: () => Navigator.pop(ctx, text.trim()),
          child: AppText(ctx.l10n.continueLabel),
        ),
      ],
    ),
  );
}
