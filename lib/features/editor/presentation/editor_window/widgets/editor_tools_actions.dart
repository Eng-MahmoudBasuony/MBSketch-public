import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';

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
      ElevatedButton.icon(
        onPressed: onSave,
        icon: const Icon(Icons.save_outlined),
        label: Text(context.tr('Save')),
      ),
      OutlinedButton.icon(
        onPressed: onPreview,
        icon: const Icon(Icons.play_arrow),
        label: Text(context.tr('Preview')),
      ),
      OutlinedButton.icon(
        onPressed: onExport,
        icon: const Icon(Icons.file_upload_outlined),
        label: Text(context.tr('Export')),
      ),
      OutlinedButton.icon(
        onPressed: onSceneSettings,
        icon: const Icon(Icons.settings_outlined),
        label: Text(context.tr('Scene Settings')),
      ),
      OutlinedButton.icon(
        onPressed: onProjectSettings,
        icon: const Icon(Icons.settings_outlined),
        label: Text(context.tr('Project Settings')),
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
