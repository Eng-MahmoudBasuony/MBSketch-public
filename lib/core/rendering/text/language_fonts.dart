import 'dart:convert';

import 'package:flutter/services.dart';

import '../../document/domain/project.dart';
import '../../document/domain/code_text.dart';

/// In source code, ASCII whitespace and punctuation keep the selected Latin
/// monospace face even beside Arabic comments/strings. Ordinary bilingual text
/// retains its established nearby-script neutral-character policy.
List<bool> graphicFontPositions(Graphic graphic, String text) {
  final result = arabicFontPositions(text);
  if (hasCodeTextLayout(graphic.sourceJson)) {
    for (var i = 0; i < text.length; i++) {
      if (text.codeUnitAt(i) <= 0x7f) result[i] = false;
    }
  }
  return result;
}

/// UTF-16 indices match the shaping and formatting APIs. Neutral characters
/// follow nearby script; combining marks and surrogate pairs stay together.
List<bool> arabicFontPositions(String text) {
  final result = List<bool?>.filled(text.length, null);
  bool? previous;
  var offset = 0;
  for (final rune in text.runes) {
    if (rune == 10) previous = null;
    final arabic =
        (rune >= 0x0600 && rune <= 0x08ff) ||
        (rune >= 0xfb50 && rune <= 0xfdff) ||
        (rune >= 0xfe70 && rune <= 0xfeff);
    final latin =
        (rune >= 0x30 && rune <= 0x39) ||
        (rune >= 0x41 && rune <= 0x5a) ||
        (rune >= 0x61 && rune <= 0x7a) ||
        (rune >= 0xc0 && rune <= 0x02af);
    if (arabic || latin) previous = arabic;
    final length = rune > 0xffff ? 2 : 1;
    for (var i = 0; i < length; i++) {
      result[offset++] = previous;
    }
  }
  bool next = false;
  for (var i = text.length - 1; i >= 0; i--) {
    if (text.codeUnitAt(i) == 10) next = false;
    next = result[i] ?? next;
    result[i] = next;
  }
  return result.cast<bool>();
}

Future<Uint8List> languageFontBytes(
  Graphic g,
  bool arabic,
  bool bold, {
  String? variantData,
}) async {
  if (variantData != null && variantData.isNotEmpty) {
    return base64Decode(variantData);
  }
  final selected = arabic ? g.languageFonts.arabic : g.languageFonts.english;
  if (selected.data.isNotEmpty) return base64Decode(selected.data);
  final family = selected.automatic
      ? (arabic ? 'Noto Sans Arabic' : 'Noto Sans')
      : selected.name;
  final path = family == 'Noto Sans Arabic'
      ? 'assets/fonts/NotoSansArabic.ttf'
      : 'assets/fonts/NotoSans-${bold ? 'Bold' : 'Regular'}.ttf';
  return bundledFontBytes(path);
}

Future<Uint8List> bundledFontBytes(String path) async {
  final data = await rootBundle.load(path);
  return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
}
