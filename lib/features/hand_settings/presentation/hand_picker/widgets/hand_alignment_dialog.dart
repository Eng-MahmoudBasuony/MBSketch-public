import 'package:flutter/material.dart';

import '../../../../../core/document/domain/custom_hand_placement.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import 'custom_hand_alignment.dart';

Future<CustomHandPlacement?> showHandAlignment(
  BuildContext context,
  String encoded,
  CustomHandPlacement initial,
) {
  var value = initial, valid = true;
  return showDialog<CustomHandPlacement>(
    context: context,
    barrierDismissible: false,
    builder: (_) => StatefulBuilder(
      builder: (context, update) => AppDialog.alert(
        title: AppText(context.l10n.adjustImportedHand),
        content: SizedBox(
          width: 460,
          height: 400,
          child: SingleChildScrollView(
            child: CustomHandAlignment(
              encodedImage: encoded,
              value: value,
              onChanged: (v) => update(() => value = v),
              onValidityChanged: (v) {
                if (valid != v) update(() => valid = v);
              },
            ),
          ),
        ),
        actions: [
          AppButton.text(
            onPressed: () => Navigator.pop(context),
            child: AppText(context.l10n.cancel),
          ),
          AppButton.primary(
            onPressed: valid ? () => Navigator.pop(context, value) : null,
            child: AppText(context.l10n.apply),
          ),
        ],
      ),
    ),
  );
}
