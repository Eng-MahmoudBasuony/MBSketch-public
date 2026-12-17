part of 'graphic.dart';

/// The established portable format; unknown fields remain in sourceJson.
abstract final class _GraphicJsonCodec {
  static Map<String, dynamic> encode(Graphic graphic) => {
    for (final entry in graphic.sourceJson.entries)
      if (entry.key != 'FlutterFontVariants') entry.key: entry.value,
    if (graphic.fontVariants.faces.isNotEmpty)
      'FlutterFontVariants': graphic.fontVariants.toJson(),
    '\$type': graphic.text == null ? 'drawing' : 'text',
    'FlutterId': graphic.id,
    'Name': graphic.name,
    'SVGText': graphic.svg,
    'RawText': graphic.text,
    'X': graphic.x,
    'Y': graphic.y,
    'Width': graphic.width,
    'Height': graphic.height,
    'FlutterRotation': graphic.rotation,
    'Delay': graphic.delay,
    'Duration': graphic.duration,
    'IsVisible': graphic.visible,
    'IsLocked': graphic.locked,
    'GroupId': graphic.groupId,
    'SelectedFontFamilyString': graphic.font,
    'SelectedFontSize': graphic.fontSize,
    'IsBold': graphic.bold,
    'IsItalic': graphic.italic,
    'IsUnderline': graphic.underline,
    'IsStrikethrough': graphic.strike,
    'SelectedColorHex': '#${graphic.color.toRadixString(16).padLeft(8, '0')}',
    'FlutterFontData': graphic.fontData,
    if (graphic.languageFonts.enabled ||
        graphic.sourceJson.containsKey('FlutterLanguageFonts'))
      'FlutterLanguageFonts': graphic.languageFonts.toJson(),
    'FormatRuns': graphic.formatRuns.map((r) => r.toJson()).toList(),
  };
  static Graphic decode(Map<String, dynamic> j) => Graphic(
    sourceJson: freezeSource(j),
    id: j['FlutterId'],
    name: j['Name'] ?? j['RawText'] ?? 'Graphic',
    svg: j['SVGText'],
    text: j['RawText'],
    x: number(j['X']),
    y: number(j['Y']),
    width: math.max(1, number(j['Width'], 100)),
    height: math.max(1, number(j['Height'], 100)),
    rotation: number(j['FlutterRotation']),
    delay: math.max(0, number(j['Delay'])),
    duration: math.max(0, number(j['Duration'], 1)),
    visible: j['IsVisible'] != false,
    locked: j['IsLocked'] == true,
    groupId: j['GroupId'],
    font: j['SelectedFontFamilyString'] ?? 'Noto Sans',
    fontSize: number(j['SelectedFontSize'], 32),
    bold: j['IsBold'] == true,
    italic: j['IsItalic'] == true,
    underline: j['IsUnderline'] == true,
    strike: j['IsStrikethrough'] == true,
    color: parseColor(j['SelectedColorHex']),
    fontData: j['FlutterFontData'],
    fontVariants: FontVariants.fromJson(j['FlutterFontVariants']),
    languageFonts: TextLanguageFonts.fromJson(j['FlutterLanguageFonts']),
    formatRuns: (j['FormatRuns'] as List? ?? [])
        .map((r) => TextFormatRun.fromJson(Map<String, dynamic>.from(r)))
        .toList(),
  );
}
