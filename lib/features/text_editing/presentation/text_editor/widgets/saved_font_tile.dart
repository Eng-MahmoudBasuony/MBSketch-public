import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../domain/contracts/saved_font_store.dart';

class SavedFontTile extends StatelessWidget {
  const SavedFontTile({super.key, required this.font, required this.onRemove});
  final SavedFont font;
  final Future<void> Function() onRemove;
  @override
  Widget build(BuildContext context) => ListTile(
    leading: const Icon(Icons.offline_pin_outlined),
    title: AppText(font.name),
    subtitle: AppText(context.l10n.availableOffline),
    trailing: AppIconButton(
      tooltip: context.l10n.removeSavedFont,
      icon: const Icon(Icons.delete_outline),
      onPressed: () async {
        final remove = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AppDialog.alert(
            title: AppText(dialogContext.l10n.removeSavedFontConfirmation),
            content: AppText(
              dialogContext.l10n.textAlreadyUsingFontKeepsEmbeddedCopy,
            ),
            actions: [
              AppButton.text(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: AppText(dialogContext.l10n.cancel),
              ),
              AppButton.primary(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: AppText(dialogContext.l10n.remove),
              ),
            ],
          ),
        );
        if (remove == true) {
          await onRemove();
        }
      },
    ),
    onTap: () => Navigator.pop(context, 'saved:${font.id}'),
  );
}
