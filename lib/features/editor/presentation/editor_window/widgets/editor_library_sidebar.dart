import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../../design_system/presentation/fields/app_text_field.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../../image_elements/presentation/svg_guide/svg_guide_dialog.dart';

/// The editor supplies the current panel once, independently of scene selection.
/// Keep the search field in the same slot when switching library tabs.
class EditorLibrarySidebar extends StatelessWidget {
  const EditorLibrarySidebar({
    super.key,
    required this.tab,
    required this.onSelectTab,
    required this.onSearch,
    required this.onManage,
    required this.onImportImage,
    required this.onImportSvg,
    required this.content,
  });

  final int tab;
  final ValueChanged<int> onSelectTab;
  final ValueChanged<String> onSearch;
  final VoidCallback onManage, onImportImage, onImportSvg;
  final Widget content;

  @override
  Widget build(BuildContext context) {
    final labels = context.l10n;
    return Material(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: AppText(
                    labels.libraryLabel,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                AppIconButton(
                  tooltip: labels.manageLibrary,
                  icon: const Icon(Icons.folder_open_outlined),
                  onPressed: onManage,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: AppTextField(
              onChanged: onSearch,
              decoration: InputDecoration(
                hintText: labels.searchLibrary,
                prefixIcon: const Icon(Icons.search),
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (final (index, item) in [
                (Icons.category, labels.shapes),
                (Icons.photo_library_outlined, labels.graphics),
                (Icons.text_fields, labels.text),
                (Icons.dashboard_outlined, labels.templates),
              ].indexed)
                AppIconButton(
                  tooltip: item.$2,
                  color: tab == index
                      ? Theme.of(context).colorScheme.primary
                      : null,
                  onPressed: () => onSelectTab(index),
                  icon: Icon(item.$1),
                ),
            ],
          ),
          Expanded(child: content),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppButton.secondaryIcon(
                  onPressed: onImportImage,
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  label: AppText(labels.importPngJpeg),
                ),
                AppButton.secondaryIcon(
                  onPressed: onImportSvg,
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  label: AppText(labels.importSvg),
                ),
                const SvgGuideButton(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class EditorLibraryTextTab extends StatelessWidget {
  const EditorLibraryTextTab({super.key, required this.onAdd});
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      AppText(context.l10n.text, style: const TextStyle(fontSize: 20)),
      const SizedBox(height: 12),
      AppText(
        context.l10n.chooseFontAdjustStylePreviewActualDrawingBeforeAddingIt,
      ),
      const SizedBox(height: 16),
      AppButton.elevatedIcon(
        onPressed: onAdd,
        icon: const Icon(Icons.text_fields),
        label: AppText(context.l10n.addText),
      ),
    ],
  );
}
