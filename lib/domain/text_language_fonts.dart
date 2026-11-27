import 'dart:convert';

/// Fonts are rendered locally, never drawn by the model or sent in AI prompts.
class TextFontFace {
  const TextFontFace({this.name = '', this.data = ''});
  final String name, data;
  bool get automatic => name.isEmpty;
  String familyFor(String text) => automatic
      ? (RegExp(r'[\u0600-\u06ff]').hasMatch(text)
            ? 'Noto Sans Arabic'
            : 'Noto Sans')
      : name;
  Map<String, dynamic> toJson() => {'name': name, 'data': data};
  factory TextFontFace.fromJson(dynamic value) {
    if (value == null) return const TextFontFace();
    if (value is! Map || value['name'] is! String || value['data'] is! String) {
      throw const FormatException('Invalid studio font');
    }
    final name = value['name'] as String, data = value['data'] as String;
    if (name.length > 200 ||
        data.length > 44739244 ||
        (data.isNotEmpty &&
            (name.isEmpty || base64Decode(data).length > 32 * 1024 * 1024))) {
      throw const FormatException('Invalid studio font');
    }
    return TextFontFace(name: name, data: data);
  }
}

/// Optional explicit script preferences. Disabled settings retain both choices.
class TextLanguageFonts {
  const TextLanguageFonts({
    this.enabled = false,
    this.arabic = const TextFontFace(),
    this.english = const TextFontFace(),
  });
  final bool enabled;
  final TextFontFace arabic, english;
  TextLanguageFonts copyWith({
    bool? enabled,
    TextFontFace? arabic,
    TextFontFace? english,
  }) => TextLanguageFonts(
    enabled: enabled ?? this.enabled,
    arabic: arabic ?? this.arabic,
    english: english ?? this.english,
  );
  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'arabic': arabic.toJson(),
    'english': english.toJson(),
  };
  factory TextLanguageFonts.fromJson(dynamic value) {
    if (value == null) return const TextLanguageFonts();
    if (value is! Map || value['enabled'] is! bool) {
      throw const FormatException('Invalid language fonts');
    }
    return TextLanguageFonts(
      enabled: value['enabled'] as bool,
      arabic: TextFontFace.fromJson(value['arabic']),
      english: TextFontFace.fromJson(value['english']),
    );
  }
}
