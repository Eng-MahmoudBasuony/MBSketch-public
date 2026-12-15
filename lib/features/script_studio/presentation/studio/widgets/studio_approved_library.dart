import 'package:flutter/material.dart';

import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/fields/app_text_field.dart';
import '../../../../design_system/presentation/images/app_image.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../domain/studio_document.dart';

import 'studio_element_name.dart';

class StudioApprovedLibrary extends StatefulWidget {
  const StudioApprovedLibrary({
    super.key,
    required this.assets,
    required this.style,
    required this.busy,
    required this.libraryEmpty,
    required this.onOpenLibrary,
    required this.search,
  });
  final List<StudioAsset> assets;
  final String style;
  final bool busy;
  final bool libraryEmpty;
  final VoidCallback onOpenLibrary;
  final TextEditingController search;
  @override
  State<StudioApprovedLibrary> createState() => _StudioApprovedLibraryState();
}

class _StudioApprovedLibraryState extends State<StudioApprovedLibrary> {
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      AppTextField(
        controller: widget.search,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: context.l10n.searchNamesCategoriesTags,
          prefixIcon: const Icon(Icons.search),
        ),
      ),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: AppButton.textIcon(
          onPressed: widget.busy ? null : widget.onOpenLibrary,
          icon: const Icon(Icons.folder_open),
          label: AppText(context.l10n.openLibraryFolder),
        ),
      ),
      if (widget.libraryEmpty) AppText(context.l10n.noApprovedDrawingsYet),
      for (final a in searchAssets(
        widget.assets,
        widget.search.text,
        limit: 500,
        style: widget.style,
      ))
        Card(
          child: ListTile(
            leading: SizedBox(
              width: 64,
              height: 64,
              child: AppImage.svgString(a.svg),
            ),
            title: StudioElementName(a.element),
            subtitle: AppText(
              '${a.model == 'built-in' ? context.l10n.builtIllustration : context.localizeMessage(a.element.category)} · ${a.element.tags.join('، ')}',
            ),
          ),
        ),
    ],
  );
}
