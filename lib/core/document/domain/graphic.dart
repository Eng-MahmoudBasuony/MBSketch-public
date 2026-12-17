import 'dart:ui';
import 'dart:math' as math;

import 'project_json_values.dart';
import 'text_language_fonts.dart';
import 'text_format.dart';
import 'font_variants.dart';
export 'font_variants.dart';

part 'graphic_json_codec.dart';

const graphicSynchronizationKey = 'FlutterGraphicSync';

class Graphic {
  Graphic({
    Map<String, dynamic> sourceJson = const {},
    String? id,
    this.name = 'Graphic',
    this.svg,
    this.text,
    this.x = 0,
    this.y = 0,
    this.width = 100,
    this.height = 100,
    this.rotation = 0,
    this.delay = 0,
    this.duration = 1,
    this.visible = true,
    this.locked = false,
    this.groupId,
    this.font = 'Noto Sans',
    this.fontSize = 32,
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.strike = false,
    this.color = 0xff000000,
    this.fontData,
    this.fontVariants = const FontVariants.empty(),
    this.languageFonts = const TextLanguageFonts(),
    List<TextFormatRun> formatRuns = const [],
  }) : sourceJson = freezeSource(sourceJson),
       formatRuns = List.unmodifiable(formatRuns),
       id = id ?? newId();
  final Map<String, dynamic> sourceJson;
  final List<TextFormatRun> formatRuns;
  final TextLanguageFonts languageFonts;
  final FontVariants fontVariants;
  FontVariant? variantFor(TextFormatRun run, {bool arabic = false}) =>
      fontVariants.faces[FontVariants.key(
        languageFonts.enabled ? arabic : null,
        run.bold,
        run.italic,
      )];
  final String id, name, font;
  final String? svg, text, groupId, fontData;
  final double x, y, width, height, rotation, delay, duration, fontSize;
  final bool visible, locked, bold, italic, underline, strike;
  final int color;
  Rect get rect => Rect.fromLTWH(x, y, width, height);
  bool get isGeneratedSpeechEmphasis {
    final sync = sourceJson[graphicSynchronizationKey];
    return sync is Map && sync['generated'] == true;
  }

  Graphic copyWith({
    Map<String, dynamic>? sourceJson,
    String? id,
    String? name,
    String? svg,
    String? text,
    double? x,
    double? y,
    double? width,
    double? height,
    double? rotation,
    double? delay,
    double? duration,
    bool? visible,
    bool? locked,
    String? groupId,
    bool clearGroup = false,
    String? font,
    double? fontSize,
    bool? bold,
    bool? italic,
    bool? underline,
    bool? strike,
    int? color,
    String? fontData,
    FontVariants? fontVariants,
    bool clearFontData = false,
    TextLanguageFonts? languageFonts,
    List<TextFormatRun>? formatRuns,
  }) => Graphic(
    formatRuns: formatRuns ?? this.formatRuns,
    fontVariants:
        fontVariants ??
        (clearFontData ||
                (fontData != null && fontData != this.fontData) ||
                (languageFonts != null && languageFonts != this.languageFonts)
            ? const FontVariants.empty()
            : this.fontVariants),
    languageFonts: languageFonts ?? this.languageFonts,
    sourceJson: sourceJson ?? this.sourceJson,
    id: id ?? this.id,
    name: name ?? this.name,
    svg: svg ?? this.svg,
    text: text ?? this.text,
    x: x ?? this.x,
    y: y ?? this.y,
    width: width ?? this.width,
    height: height ?? this.height,
    rotation: rotation ?? this.rotation,
    delay: delay ?? this.delay,
    duration: duration ?? this.duration,
    visible: visible ?? this.visible,
    locked: locked ?? this.locked,
    groupId: clearGroup ? null : groupId ?? this.groupId,
    font: font ?? this.font,
    fontSize: fontSize ?? this.fontSize,
    bold: bold ?? this.bold,
    italic: italic ?? this.italic,
    underline: underline ?? this.underline,
    strike: strike ?? this.strike,
    color: color ?? this.color,
    fontData: clearFontData ? null : fontData ?? this.fontData,
  );
  Map<String, dynamic> toJson() => _GraphicJsonCodec.encode(this);
  factory Graphic.fromJson(Map<String, dynamic> json) =>
      _GraphicJsonCodec.decode(json);
}
