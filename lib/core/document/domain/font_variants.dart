import 'dart:convert';

/// A style may reuse the primary face (empty data) if it is already italic.
typedef FontVariant = ({String data, bool italic});

/// Only the style files used by the text travel with the layer.
class FontVariants {
  const FontVariants.empty() : faces = const {};
  FontVariants(Map<String, FontVariant> values)
    : faces = Map.unmodifiable(values);
  final Map<String, FontVariant> faces;

  static String key(bool? arabic, bool bold, bool italic) {
    final script = arabic == null
        ? 'main'
        : arabic
        ? 'ar'
        : 'en';
    return '$script-${bold ? 'b' : ''}${italic ? 'i' : ''}';
  }

  Map<String, dynamic> toJson() => {
    for (final entry in faces.entries)
      entry.key: {'data': entry.value.data, 'italic': entry.value.italic},
  };

  factory FontVariants.fromJson(Object? json) {
    if (json == null) return const FontVariants.empty();
    if (json is! Map || json.length > 9) {
      throw const FormatException('Invalid font variants');
    }
    final result = <String, FontVariant>{};
    for (final entry in json.entries) {
      final key = entry.key, face = entry.value;
      if (key is! String ||
          !RegExp(r'^(main|ar|en)-(b|i|bi)$').hasMatch(key) ||
          face is! Map ||
          face['italic'] is! bool ||
          face['data'] is! String) {
        throw const FormatException('Invalid font variant');
      }
      final data = face['data'] as String;
      if (data.length > 44739244 ||
          base64Decode(data).length > 32 * 1024 * 1024) {
        throw const FormatException('Oversized font variant');
      }
      result[key] = (data: data, italic: face['italic'] as bool);
    }
    return FontVariants(result);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FontVariants &&
          faces.length == other.faces.length &&
          faces.entries.every((e) => other.faces[e.key] == e.value);
  @override
  int get hashCode => Object.hashAllUnordered(
    faces.entries.map((e) => Object.hash(e.key, e.value)),
  );
}
