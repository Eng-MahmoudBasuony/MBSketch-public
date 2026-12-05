import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/generation/domain/studio_design.dart';
import 'package:mbsketch/features/script_studio/domain/studio_typography.dart';

void main() {
  const design = StudioDesign(
    style: sketchStudioStyle,
    titleFont: TextFontFace(name: 'Title'),
    bodyFont: TextFontFace(name: 'Body'),
    titleLanguages: TextLanguageFonts(
      enabled: true,
      arabic: TextFontFace(name: 'Arabic'),
      english: TextFontFace(name: 'English'),
    ),
    bodyLanguages: TextLanguageFonts(arabic: TextFontFace(name: 'Body Arabic')),
  );
  test(
    'editing one language retains the other language, role and drawing style',
    () {
      final changed = StudioTypography.withFont(
        design,
        StudioTextRole.title,
        const TextFontFace(name: 'New Arabic', data: 'original-font-bytes'),
        language: StudioTextLanguage.arabic,
      );
      expect(changed.titleLanguages.arabic.name, 'New Arabic');
      expect(changed.titleLanguages.arabic.data, 'original-font-bytes');
      expect(
        changed.titleLanguages.english,
        same(design.titleLanguages.english),
      );
      expect(changed.bodyLanguages, same(design.bodyLanguages));
      expect(changed.titleFont, same(design.titleFont));
      expect(changed.bodyFont, same(design.bodyFont));
      expect(changed.style, sketchStudioStyle);
      expect(changed.titleLanguages.enabled, true);
    },
  );
  test(
    'turning separate fonts off and on preserves authored language choices',
    () {
      final disabled = StudioTypography.withLanguageMode(
        design,
        StudioTextRole.title,
        false,
      );
      final enabled = StudioTypography.withLanguageMode(
        disabled,
        StudioTextRole.title,
        true,
      );
      expect(enabled.toJson(), design.toJson());
      expect(disabled.bodyLanguages, same(design.bodyLanguages));
    },
  );
}
