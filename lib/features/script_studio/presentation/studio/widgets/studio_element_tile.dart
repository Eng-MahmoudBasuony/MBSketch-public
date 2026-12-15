import 'package:flutter/material.dart';

import '../../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../../design_system/presentation/images/app_image.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../domain/studio_document.dart';

import 'studio_element_name.dart';

class StudioElementTile extends StatelessWidget {
  const StudioElementTile({
    super.key,
    required this.element,
    required this.asset,
    required this.reused,
    required this.onChoose,
    required this.onRedraw,
  });
  final StudioElement element;
  final StudioAsset? asset;
  final bool reused;
  final VoidCallback? onChoose;
  final VoidCallback? onRedraw;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final label = switch ((element.isText, reused, asset)) {
      (true, _, _) => l10n.editableText,
      (_, true, _) => l10n.reusedLibrary,
      (_, _, null) => l10n.newDrawingNeeded,
      _ => l10n.draftDrawing,
    };
    final thumbnail = switch ((element.isText, asset)) {
      (true, _) => const Icon(Icons.text_fields),
      (_, final drawing?) => AppImage.svgString(drawing.svg),
      _ => const Icon(Icons.draw_outlined),
    };
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: SizedBox(width: 48, height: 48, child: thumbnail),
      title: StudioElementName(element),
      subtitle: AppText(label),
      trailing: element.isText
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIconButton(
                  tooltip: l10n.chooseApprovedDrawing,
                  onPressed: onChoose,
                  icon: const Icon(Icons.collections_bookmark_outlined),
                ),
                AppIconButton(
                  tooltip: l10n.redrawElement,
                  onPressed: onRedraw,
                  icon: const Icon(Icons.edit_outlined),
                ),
              ],
            ),
    );
  }
}
