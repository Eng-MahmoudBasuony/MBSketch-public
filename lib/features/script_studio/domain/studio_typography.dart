import '../../../core/generation/domain/studio_design.dart';

enum StudioTextRole { title, body }

enum StudioTextLanguage { arabic, english }

/// Font edits retain the other role and language exactly as authored.
abstract final class StudioTypography {
  static TextLanguageFonts languages(
    StudioDesign design,
    StudioTextRole role,
  ) => switch (role) {
    StudioTextRole.title => design.titleLanguages,
    StudioTextRole.body => design.bodyLanguages,
  };

  static StudioTextFont commonFont(StudioDesign design, StudioTextRole role) =>
      switch (role) {
        StudioTextRole.title => design.titleFont,
        StudioTextRole.body => design.bodyFont,
      };

  static StudioDesign withFont(
    StudioDesign design,
    StudioTextRole role,
    StudioTextFont font, {
    StudioTextLanguage? language,
  }) {
    if (language == null) {
      return switch (role) {
        StudioTextRole.title => design.copyWith(titleFont: font),
        StudioTextRole.body => design.copyWith(bodyFont: font),
      };
    }
    final current = languages(design, role);
    final updated = switch (language) {
      StudioTextLanguage.arabic => current.copyWith(arabic: font),
      StudioTextLanguage.english => current.copyWith(english: font),
    };
    return _withLanguages(design, role, updated);
  }

  static StudioDesign withLanguageMode(
    StudioDesign design,
    StudioTextRole role,
    bool enabled,
  ) => _withLanguages(
    design,
    role,
    languages(design, role).copyWith(enabled: enabled),
  );

  static StudioDesign _withLanguages(
    StudioDesign design,
    StudioTextRole role,
    TextLanguageFonts fonts,
  ) => switch (role) {
    StudioTextRole.title => design.copyWith(titleLanguages: fonts),
    StudioTextRole.body => design.copyWith(bodyLanguages: fonts),
  };
}
