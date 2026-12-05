import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

/// The same commands adapt to the space above the layers without hiding them.
class EditorToolsActions extends StatelessWidget {
  const EditorToolsActions({
    super.key,
    required this.expanded,
    required this.onSave,
    required this.onPreview,
    required this.onExport,
    required this.onSceneSettings,
    required this.onProjectSettings,
  });
  static const expandedHeight = 560.0;
  final bool expanded;
  final VoidCallback? onSave,
      onPreview,
      onExport,
      onSceneSettings,
      onProjectSettings;
  @override
  Widget build(BuildContext context) {
    final controls = [
      AppButton.elevatedIcon(
        onPressed: onSave,
        icon: const Icon(Icons.save_outlined),
        label: AppText(context.l10n.save),
      ),
      AppButton.secondaryIcon(
        onPressed: onPreview,
        icon: const Icon(Icons.play_arrow),
        label: AppText(context.l10n.preview),
      ),
      AppButton.secondaryIcon(
        onPressed: onExport,
        icon: const Icon(Icons.file_upload_outlined),
        label: AppText(context.l10n.exportLabel),
      ),
      AppButton.secondaryIcon(
        onPressed: onSceneSettings,
        icon: const Icon(Icons.settings_outlined),
        label: AppText(context.l10n.sceneSettings),
      ),
      AppButton.secondaryIcon(
        onPressed: onProjectSettings,
        icon: const Icon(Icons.settings_outlined),
        label: AppText(context.l10n.projectSettings),
      ),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: expanded
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, control) in controls.indexed) ...[
                  if (index > 0)
                    index == 3
                        ? const Divider(height: 24)
                        : const SizedBox(height: 8),
                  control,
                ],
              ],
            )
          : Wrap(
              spacing: 6,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: controls,
            ),
    );
  }
}
