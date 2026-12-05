import 'package:flutter/material.dart';

import '../../../../../core/generation/domain/studio_design.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../domain/studio_typography.dart';

typedef ChooseStudioFont = Future<void> Function(
  StudioTextRole role, {
  StudioTextLanguage? language,
});

class StudioFontControls extends StatelessWidget {
  const StudioFontControls({
    super.key,
    required this.design,
    required this.role,
    required this.busy,
    required this.onChoose,
    required this.onLanguageModeChanged,
  });
  final StudioDesign design;
  final StudioTextRole role;
  final bool busy;
  final ChooseStudioFont onChoose;
  final ValueChanged<bool> onLanguageModeChanged;

  String _roleLabel(BuildContext context) => switch (role) {
    StudioTextRole.title => context.l10n.titleFont,
    StudioTextRole.body => context.l10n.bodyFont,
  };

  Widget _choice(
    BuildContext context,
    StudioTextFont font, {
    StudioTextLanguage? language,
  }) {
    final label = switch (language) {
      null => _roleLabel(context),
      StudioTextLanguage.arabic => context.l10n.arabicFont,
      StudioTextLanguage.english => context.l10n.englishFont,
    };
    final name = font.automatic
        ? context.l10n.automaticByTextLanguage
        : font.name;
    final suffix = language == null ? 'font' : '${language.name}-font';
    return AppButton.secondaryIcon(
      key: ValueKey('studio-${role.name}-$suffix'),
      onPressed: busy ? null : () => onChoose(role, language: language),
      icon: Icon(
        language == null ? Icons.font_download_outlined : Icons.translate,
      ),
      label: AppText('$label: $name'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pair = StudioTypography.languages(design, role);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 16,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            AppText(
              _roleLabel(context),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            DropdownButton<bool>(
              key: ValueKey('studio-${role.name}-language-mode'),
              value: pair.enabled,
              items: [
                DropdownMenuItem(
                  value: false,
                  child: AppText(context.l10n.oneFontBothLanguages),
                ),
                DropdownMenuItem(
                  value: true,
                  child: AppText(context.l10n.separateArabicEnglishFonts),
                ),
              ],
              onChanged: busy
                  ? null
                  : (value) {
                      if (value != null) onLanguageModeChanged(value);
                    },
            ),
          ],
        ),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: pair.enabled
              ? [
                  _choice(
                    context,
                    pair.arabic,
                    language: StudioTextLanguage.arabic,
                  ),
                  _choice(
                    context,
                    pair.english,
                    language: StudioTextLanguage.english,
                  ),
                ]
              : [_choice(context, StudioTypography.commonFont(design, role))],
        ),
        if (pair.enabled)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: AppText(
              context.l10n.mixedTextUsesEachLanguageFontWithinSameEditableText,
            ),
          ),
      ],
    );
  }
}
