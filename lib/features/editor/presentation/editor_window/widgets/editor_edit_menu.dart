import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../../design_system/presentation/menus/app_menu.dart';
import '../../../../design_system/presentation/theme/header_menu_tokens.dart';

class EditorEditMenu extends StatelessWidget {
  const EditorEditMenu({
    super.key,
    required this.compact,
    required this.onSelected,
    required this.canComplete,
  });
  final bool compact;
  final ValueGetter<bool> canComplete;
  final ValueChanged<String> onSelected;
  @override
  Widget build(BuildContext context) {
    final text = context.l10n;
    return AppMenuButton<String>(
      tooltip: text.edit,
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final (value, label) in [
          ('undo', text.undo),
          ('redo', text.redo),
          ('copy', text.copyGraphic),
          ('cut', text.cutGraphic),
          ('paste', text.pasteGraphic),
          ('completeArtwork', text.completeSelectedArtworkAi),
          ('separateArtwork', text.separateElementsIndependentTiming),
          ('duplicate', text.duplicate),
          ('group', text.group),
          ('ungroup', text.ungroup),
          ('delete', text.delete),
        ])
          AppMenuItem(
            value: value,
            enabled:
                (value != 'completeArtwork' && value != 'separateArtwork') ||
                canComplete(),
            child: AppText(label),
          ),
      ],
      icon: compact ? const Icon(Icons.edit_outlined) : null,
      child: compact
          ? null
          : Padding(
              padding: HeaderMenuTokens.labelPadding,
              child: AppText(text.edit),
            ),
    );
  }
}
