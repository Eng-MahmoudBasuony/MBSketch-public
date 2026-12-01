import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// Independent test fixtures read from the authored catalogs, not the runtime
/// message adapter. Legacy keys keep existing exact UI expectations intact.
final Map<String, String> arbArabicStrings = _readArabicCatalog();

String expectedUiText(
  BuildContext context,
  String english, [
  Map<String, Object> arguments = const {},
]) {
  final locale = Localizations.localeOf(context).languageCode;
  var value = locale == 'ar' ? arbArabicStrings[english] ?? english : english;
  if (english == '{count} scenes') {
    final catalog = jsonDecode(
      File('lib/l10n/arb/app_$locale.arb').readAsStringSync(),
    ) as Map<String, dynamic>;
    value = formatArbPlural(catalog['sceneCount'] as String, locale, arguments);
  }
  for (final argument in arguments.entries) {
    value = value.replaceAll('{${argument.key}}', argument.value.toString());
  }
  return value;
}

/// Test-side formatting reads plural clauses from the authored ARB. It never
/// asks the production adapter for the expected UI value.
String formatArbPlural(
  String source,
  String locale,
  Map<String, Object> arguments,
) {
  final header = RegExp(r'^\{(\w+),\s*plural,\s*').firstMatch(source);
  if (header == null) throw const FormatException('Expected a plural message');
  final count = arguments[header[1]];
  if (count is! num) {
    throw const FormatException('Plural count must be numeric');
  }
  final clauses = <String, String>{};
  var cursor = header.end;
  while (cursor < source.length - 1) {
    final selector = RegExp(r'\s*(\w+|=\d+)\s*\{')
        .matchAsPrefix(source, cursor);
    if (selector == null) throw const FormatException('Invalid plural clause');
    final start = selector.end;
    cursor = start;
    var depth = 1;
    while (cursor < source.length && depth > 0) {
      if (source[cursor] == '{') depth++;
      if (source[cursor] == '}') depth--;
      cursor++;
    }
    if (depth != 0) throw const FormatException('Unclosed plural clause');
    clauses[selector[1]!] = source.substring(start, cursor - 1);
  }
  final selected =
      clauses['=$count'] ??
      Intl.plural(
        count,
        zero: clauses['zero'],
        one: clauses['one'],
        two: clauses['two'],
        few: clauses['few'],
        many: clauses['many'],
        other: clauses['other']!,
        locale: locale,
      );
  return decodeArbMessage(selected);
}

Map<String, String> _readArabicCatalog() {
  final english = jsonDecode(
    File('lib/l10n/arb/app_en.arb').readAsStringSync(),
  ) as Map<String, dynamic>;
  final arabic = jsonDecode(
    File('lib/l10n/arb/app_ar.arb').readAsStringSync(),
  ) as Map<String, dynamic>;
  final translated = <String, String>{};
  for (final id in english.keys.where((key) => !key.startsWith('@'))) {
    final metadata = english['@$id'] as Map<String, dynamic>?;
    final legacy = metadata?['x-legacyKey'];
    if (legacy is! String || metadata?['x-legacyDictionary'] != true) continue;
    final value = arabic[id];
    if (value is! String || value.isEmpty) {
      throw FormatException('Missing Arabic translation for $id ($legacy)');
    }
    if (translated.containsKey(legacy)) {
      throw FormatException('Duplicate legacy translation key: $legacy');
    }
    translated[legacy] = decodeArbMessage(value);
  }
  return Map.unmodifiable(translated);
}

/// Undo ICU literal quoting in a message without interpreting its placeholders.
/// The migration retains simple Object placeholders and does not introduce
/// plural/select rules into existing exact-string expectations.
String decodeArbMessage(String source) {
  final decoded = StringBuffer();
  var quoted = false;
  for (var i = 0; i < source.length; i++) {
    if (source[i] != "'") {
      decoded.write(source[i]);
    } else if (i + 1 < source.length && source[i + 1] == "'") {
      decoded.write("'");
      i++;
    } else {
      quoted = !quoted;
    }
  }
  if (quoted) throw const FormatException('Unclosed ICU literal quote');
  return decoded.toString();
}
