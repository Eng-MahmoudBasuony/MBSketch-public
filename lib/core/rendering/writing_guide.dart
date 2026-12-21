part of 'letter_strokes.dart';

/// Opt-in guides for bundled and embedded faces. The font owns the actual
/// ink, spacing and counters. Never substitute Latin guides for shaped runs.
const writingKey = 'FlutterWritingGuide';
// Only a newly created text layer opts in. Absent keys remain legacy.
const automaticGuide = 'automatic-v1';
const arabicGuide = 'noto-arabic-v1';
const latinGuide = 'noto-latin-v1';

final _arabicLine = RegExp(r'^[ء-غف-يً-ْٰ ؟،.a-zA-Z]+$');
final _arabicLetter = RegExp(r'[ء-غف-ي]');
String? writingGuide(Graphic g) {
  final key = g.sourceJson[writingKey];
  final text = g.text;
  if (key == null ||
      text == null ||
      text.isEmpty ||
      text.length > 256 ||
      g.strike ||
      g.formatRuns.any((r) => r.strike) ||
      (key != automaticGuide &&
          (g.italic || g.underline || g.formatRuns.isNotEmpty))) {
    return null;
  }
  final split = g.languageFonts;
  bool available(TextFontFace face, String bundled) =>
      face.automatic || face.data.isNotEmpty || face.name == bundled;
  if (split.enabled &&
      (!available(split.arabic, 'Noto Sans Arabic') ||
          !available(split.english, 'Noto Sans'))) {
    return null;
  }
  final resolved = split.enabled || (g.fontData?.isNotEmpty ?? false);
  if (key == automaticGuide) {
    if (!resolved && g.font != 'Noto Sans' && g.font != 'Noto Sans Arabic') {
      return null;
    }
    if (!RegExp(r'[a-zA-Zء-غف-ي0-9٠-٩]').hasMatch(text) ||
        RegExp(r"[^a-zA-Zء-غف-يً-ْٰ٠-٩0-9 ؟،؛.,:;!?'’()/+_=\n-]")
            .hasMatch(text)) {
      return null;
    }
    return _arabicLetter.hasMatch(text) || RegExp('[٠-٩]').hasMatch(text)
        ? arabicGuide
        : latinGuide;
  }
  if ((key == arabicGuide || key == latinGuide) &&
      _arabicLetter.hasMatch(text) &&
      (resolved || g.font == 'Noto Sans Arabic' || g.font == 'Noto Sans') &&
      _arabicLine.hasMatch(text)) {
    return arabicGuide;
  }
  if (key == latinGuide &&
      (resolved || g.font == 'Noto Sans') &&
      !RegExp(r'[^a-zA-Z. ]').hasMatch(text)) {
    return latinGuide;
  }
  return null;
}

bool usesLetterStrokes(Graphic g) => writingGuide(g) == latinGuide;
