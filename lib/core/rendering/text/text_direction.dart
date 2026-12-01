import 'dart:ui';

import 'bidi_data.dart';
import '../../document/domain/graphic.dart';
import '../../document/domain/code_text.dart';

/// Code uses an LTR paragraph even when a comment starts in Arabic. Normal
/// text retains the existing first-strong bidi behaviour.
TextDirection graphicParagraphDirection(Graphic graphic, [String? paragraph]) =>
    hasCodeTextLayout(graphic.sourceJson)
    ? TextDirection.ltr
    : paragraphDirection(paragraph ?? graphic.text ?? '');

/// Unicode P2/P3 first-strong direction, skipping isolate contents and weak
/// numbers/marks. Independent of interface locale and approximate RTL regexes.
TextDirection paragraphDirection(String text) {
  var isolateDepth = 0;
  for (final rune in text.runes) {
    if (rune >= 0x2066 && rune <= 0x2068) {
      isolateDepth++;
      continue;
    }
    if (rune == 0x2069) {
      if (isolateDepth > 0) isolateDepth--;
      continue;
    }
    if (isolateDepth > 0) continue;
    if (rune == 10 || rune == 13 || rune == 0x2029) break;
    var low = 0, high = strongBidiRanges.length ~/ 3 - 1;
    while (low <= high) {
      final mid = (low + high) ~/ 2;
      if (rune < strongBidiRanges[mid * 3]) {
        high = mid - 1;
      } else if (rune > strongBidiRanges[mid * 3 + 1]) {
        low = mid + 1;
      } else {
        return strongBidiRanges[mid * 3 + 2] == 2
            ? TextDirection.rtl
            : TextDirection.ltr;
      }
    }
  }
  return TextDirection.ltr;
}
