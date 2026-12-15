import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_profiles/domain/design_profile.dart';
import '../../../../design_profiles/presentation/profiles/widgets/design_profile_picker.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../domain/studio_document.dart';
import '../../../domain/studio_typography.dart';
import 'studio_font_controls.dart';

class StudioDesignControls extends StatelessWidget {
  const StudioDesignControls({
    super.key,
    required this.document,
    required this.busy,
    required this.onChooseFont,
    required this.onLanguageModeChanged,
    required this.onStyleChanged,
    required this.onClearProfile,
    required this.onSelectProfile,
  });
  final StudioDocument document;
  final bool busy;
  final ChooseStudioFont onChooseFont;
  final void Function(StudioTextRole, bool) onLanguageModeChanged;
  final ValueChanged<String> onStyleChanged;
  final VoidCallback onClearProfile;
  final Future<void> Function(Future<DesignProfile?> Function())
  onSelectProfile;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppText.title(context.l10n.textDrawingStyle),
            const SizedBox(height: 8),
            StudioFontControls(
              design: document.design,
              role: StudioTextRole.title,
              busy: busy,
              onChoose: onChooseFont,
              onLanguageModeChanged: (value) =>
                  onLanguageModeChanged(StudioTextRole.title, value),
            ),
            const Divider(),
            StudioFontControls(
              design: document.design,
              role: StudioTextRole.body,
              busy: busy,
              onChoose: onChooseFont,
              onLanguageModeChanged: (value) =>
                  onLanguageModeChanged(StudioTextRole.body, value),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                DropdownButton<String>(
                  key: const ValueKey('studio-style'),
                  value: document.design.style,
                  items: [
                    DropdownMenuItem(
                      value: classicStudioStyle,
                      child: AppText(context.l10n.classicLineArt),
                    ),
                    DropdownMenuItem(
                      value: sketchStudioStyle,
                      child: AppText(context.l10n.coloredSketchnote),
                    ),
                  ],
                  onChanged: busy
                      ? null
                      : (value) {
                          if (value != null) onStyleChanged(value);
                        },
                ),
              ],
            ),
            const SizedBox(height: 8),
            AppText(
              context
                  .l10n
                  .fontsAffectEditableTextOnlyDrawingsKeepTheirOwnShapesColors,
            ),
            if (document.design.style == sketchStudioStyle)
              AppText(
                context
                    .l10n
                    .cleanBoardConnectedVisualIdeasDarkInkRestrainedPastelFillsReviewEvery,
              ),
            const SizedBox(height: 8),
            DesignProfilePicker(
              profile: document.profile,
              design: document.design,
              enabled: !busy,
              onClear: onClearProfile,
              onSelect: onSelectProfile,
            ),
          ],
        ),
      ),
    );
  }
}
