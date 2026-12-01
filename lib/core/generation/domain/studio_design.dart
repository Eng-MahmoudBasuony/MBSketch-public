import '../../document/domain/text_language_fonts.dart';
export '../../document/domain/text_language_fonts.dart';

typedef StudioTextFont = TextFontFace;

const classicStudioStyle = 'whiteboard-classic-v1';
const sketchStudioStyle = 'sketchnote-color-v1';
const studioStyles = [classicStudioStyle, sketchStudioStyle];

class StudioDesign {
  const StudioDesign({
    this.style = classicStudioStyle,
    this.titleFont = const StudioTextFont(),
    this.bodyFont = const StudioTextFont(),
    this.titleLanguages = const TextLanguageFonts(),
    this.bodyLanguages = const TextLanguageFonts(),
  });
  final String style;
  final TextLanguageFonts titleLanguages, bodyLanguages;
  final StudioTextFont titleFont, bodyFont;
  StudioDesign copyWith({
    String? style,
    StudioTextFont? titleFont,
    StudioTextFont? bodyFont,
    TextLanguageFonts? titleLanguages,
    TextLanguageFonts? bodyLanguages,
  }) => StudioDesign(
    style: style ?? this.style,
    titleLanguages: titleLanguages ?? this.titleLanguages,
    bodyLanguages: bodyLanguages ?? this.bodyLanguages,
    titleFont: titleFont ?? this.titleFont,
    bodyFont: bodyFont ?? this.bodyFont,
  );
  Map<String, dynamic> toJson() => {
    'style': style,
    'titleLanguages': titleLanguages.toJson(),
    'bodyLanguages': bodyLanguages.toJson(),
    'titleFont': titleFont.toJson(),
    'bodyFont': bodyFont.toJson(),
  };
  factory StudioDesign.fromJson(dynamic value) {
    if (value == null) return const StudioDesign();
    if (value is! Map || !studioStyles.contains(value['style'])) {
      throw const FormatException('Invalid studio style');
    }
    return StudioDesign(
      style: value['style'] as String,
      titleLanguages: TextLanguageFonts.fromJson(value['titleLanguages']),
      bodyLanguages: TextLanguageFonts.fromJson(value['bodyLanguages']),
      titleFont: StudioTextFont.fromJson(value['titleFont']),
      bodyFont: StudioTextFont.fromJson(value['bodyFont']),
    );
  }
}
