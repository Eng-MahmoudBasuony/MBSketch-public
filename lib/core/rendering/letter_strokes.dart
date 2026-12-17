import 'dart:math' as math;
import 'dart:ui';

import 'package:path_drawing/path_drawing.dart';
import 'package:vector_math/vector_math_64.dart';

import '../document/domain/project.dart';
import 'contour_ink.dart';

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

/// Each move starts a separate contact, including dots and crossbars.
/// Coordinates are relative to each glyph's ink bounds, in tenths.
const _letters = {
  'a': 'M1 2 Q9 -1 9 4 V9 M9 4 C-2 3 -1 13 9 8',
  'b': 'M1 0V9 M1 5 C10 -2 13 13 1 9',
  'c': 'M9 1 C-2 -2 -2 12 9 9',
  'd': 'M9 0V10 M9 4 C-2 -1 -2 14 9 8',
  'e': 'M1 5H9 C9 -2 1 0 1 5 Q1 11 9 9',
  'f': 'M10 1 Q4 -1 4 3 V10 M0 3H9',
  'ff': 'M5 1 Q1.8 0 1.8 3V10 M10 1Q6.8 0 6.8 3V10 M0 3H10',
  'ffi': 'M4 1 Q1.4 0 1.4 3V10 M8 1Q5.2 0 5.2 3V10 M0 3H9 M9 3V10 M9 .6V.9',
  'ffl': 'M4 1 Q1.4 0 1.4 3V10 M8 1Q5.2 0 5.2 3V10 M0 3H8 M9 0V10',
  "fl": "M6 1 Q2.7 0 2.7 3V10 M0 3H6 M8.6 0V10",
  "fi": "M6 1 Q2.7 0 2.7 3V10 M0 3H6 M8.6 3V10 M8.6 .6V.9",
  'g': 'M9 1 C-2 -2 -2 10 9 6 M9 0V7 Q9 11 1 9',
  'h': 'M1 0V10 M1 5 Q9 1 9 6V10',
  'i': 'M5 3V10 M5 .6V.9',
  'j': 'M7 2V8 Q7 10 0 9 M7 .5V.8',
  'k': 'M1 0V10 M9 3L1 7 M5 5L9 10',
  'l': 'M5 0V10',
  'm': 'M.7 0V10 M.7 3 Q5 -2 5 3V10 M5 3 Q9.3 -2 9.3 3V10',
  'n': 'M1 0V10 M1 3 Q9 -2 9 4V10',
  'o': 'M5 1 C-1 1 -1 9 5 9 S11 1 5 1',
  'p': 'M1 0V10 M1 1 C12 -3 12 10 1 6',
  'q': 'M9 1 C-2 -3 -2 10 9 6 M9 0V10',
  'r': 'M1 0V10 M1 4 Q4 0 10 1',
  's': 'M9 1 C0 -1 -2 4 5 5 S10 11 1 9',
  'tt': 'M2 0V8Q2 10 5 9 M7 0V8Q7 10 10 9 M0 2H10',
  't': 'M4 0V8 Q4 10 10 9 M0 2H9',
  'u': 'M1 0V6 Q1 12 9 7 M9 0V10',
  'v': 'M1 0L5 9L9 0',
  'w': 'M.5 0L2.7 9L5 1L7.3 9L9.5 0',
  'x': 'M1 0L9 10 M9 0L1 10',
  'y': 'M1 0L5 7 M9 0L5 7Q4 10 0 9',
  'z': 'M0 1H9L1 9H10',
  'A': 'M.6 10L5 .5L9.4 10 M2 6.5H8',
  'B': 'M1 0V10 M1 .6C11 -1 11 5 1 5 C12 4 12 11 1 9.4',
  'C': 'M9 1 C-2 -2 -2 12 9 9',
  'D': 'M1 0V10 M1 .6 C12 -1 12 11 1 9.4',
  'E': 'M1 0V9.4H10 M1 .6H10 M1 5H9',
  'F': 'M1 10V.6H10 M1 5H9',
  'G': 'M9 1 C-2 -2 -2 12 9 9 V5H5',
  'H': 'M1 0V10 M9 0V10 M1 5H9',
  'I': 'M5 0V10 M0 .6H10 M0 9.4H10',
  'J': 'M8 0V8 Q8 10 0 9',
  'K': 'M1 0V10 M9 0L1 6 M4 4L9 10',
  'L': 'M1 0V9.4H10',
  'M': 'M.7 10V.5L5 9L9.3 .5V10',
  'N': 'M1 10V.5L9 9.5V0',
  'O': 'M5 .6 C-1 .6 -1 9.4 5 9.4 S11 .6 5 .6',
  'P': 'M1 0V10 M1 .6 C12 -1 12 7 1 6',
  'Q': 'M5 .6 C-1 .6 -1 8 5 8 S11 .6 5 .6 M6 7L10 10',
  'R': 'M1 0V10 M1 .6 C11 -1 11 6 1 5.5 M5 5.5L9.5 10',
  'S': 'M9 1 C0 -1 -2 4 5 5 S10 11 1 9',
  'T': 'M0 .6H10 M5 .6V10',
  'U': 'M1 0V6 C1 11 9 11 9 6V0',
  'V': 'M.7 0L5 9.5L9.3 0',
  'W': 'M.5 0L2.7 9.5L5 .6L7.3 9.5L9.5 0',
  'X': 'M1 0L9 10 M9 0L1 10',
  'Y': 'M.7 0L5 5L9.3 0 M5 5V10',
  'Z': 'M0 .6H9L1 9.4H10',
  '0': 'M5 1 C-1 1 -1 9 5 9 C11 9 11 1 5 1',
  '1': 'M1 3L6 1V10',
  '2': 'M1 3C2 -1 11 0 8 4L1 9H10',
  '3': 'M1 1Q14 0 5 5Q14 9 1 9',
  '4': 'M7 0L1 7H10 M7 0V10',
  '5': 'M9 1H2L1 5C10 1 13 11 1 9',
  '6': 'M9 1C0 0 -2 11 6 9C12 8 9 2 1 5',
  '7': 'M0 1H9L3 10',
  '8': 'M5 5C-1 3 1 1 5 1C10 1 10 4 5 5C-2 7 1 9 5 9C10 9 11 7 5 5',
  '9': 'M9 5C-1 9 -1 0 5 1C11 1 11 10 1 9',
  ',': 'M6 1L3 9',
  ':': 'M5 1V2 M5 8V9',
  ';': 'M5 1V2 M6 7L3 10',
  '!': 'M5 0V6 M5 9V10',
  '?': 'M1 2C4 -1 12 1 7 4Q5 5 5 7 M5 9V10',
  "'": 'M5 1V9',
  '’': 'M6 1L3 9',
  '(': 'M9 0Q-4 5 9 10',
  ')': 'M1 0Q14 5 1 10',
  '/': 'M9 0L1 10',
  '+': 'M0 5H10 M5 0V10',
  '=': 'M0 1H10 M0 9H10',
  '-': 'M0 5H10',
  '_': 'M0 5H10',
  '.': 'M5 4V6',
};

final _guides = <String, Path>{};

typedef WritingLine = ({Rect bounds, int color, bool rtl});

/// The underline uses the same measured rectangle as the finished artwork.
/// Lift the nib before traversing each segment in its script direction.
InkMotion? finishWriting(
  InkMotionBuilder motion,
  List<WritingLine> lines,
  Offset origin,
) {
  for (final line in lines) {
    final rect = line.bounds.shift(-origin);
    if (rect.isEmpty) continue;
    final start = line.rtl ? rect.centerRight : rect.centerLeft;
    final end = line.rtl ? rect.centerLeft : rect.centerRight;
    final stroke = Path()
      ..moveTo(start.dx, start.dy)
      ..lineTo(end.dx, end.dy);
    motion.add(
      stroke.computeMetrics().single,
      rect.height,
      glyph: Path()..addRect(rect),
      color: line.color,
    );
  }
  return motion.build();
}

InkMotion? letterMotion(
  List<(String, Path, TextFormatRun)> letters,
  Offset origin,
  double em,
  List<WritingLine> lines, {
  bool embedded = false,
}) {
  final motion = InkMotionBuilder();
  for (final (letter, path, style) in letters) {
    if (letter.trim().isEmpty) continue;
    if (!appendLetter(
      motion,
      letter,
      path.shift(-origin),
      em,
      style,
      embedded: embedded,
    )) {
      return null;
    }
  }
  return finishWriting(motion, lines, origin);
}

/// Also used for LTR glyphs inside a shaped RTL paragraph.
bool appendLetter(
  InkMotionBuilder motion,
  String letter,
  Path glyph,
  double em,
  TextFormatRun style, {
  bool embedded = false,
}) {
  final data = _letters[letter];
  if (data == null) return false;

  final bounds = glyph.getBounds();
  if (bounds.isEmpty) return false;
  final matrix = Matrix4.identity()
    ..translateByDouble(bounds.left, bounds.top, 0, 1)
    ..scaleByDouble(bounds.width / 10, bounds.height / 10, 1, 1);
  final guide = _guides.putIfAbsent(letter, () => parseSvgPathData(data));
  final width = math.min(em * (style.bold ? .21 : .155), bounds.width * 1.4);
  for (final stroke in guide.transform(matrix.storage).computeMetrics()) {
    motion.add(
      embedded || style.italic ? _fitStroke(stroke, glyph, em) : stroke,
      width,
      glyph: glyph,
      color: style.color,
    );
  }
  return true;
}

// Preserve the order and direction of the authored stroke. Follow the nearest
// band of ink across its normal, without snapping across a wide counter.
PathMetric _fitStroke(PathMetric stroke, Path glyph, double em) {
  if (!em.isFinite || em <= 0 || stroke.length < em / 12) return stroke;
  final steps = (stroke.length * 36 / em).ceil().clamp(2, 128);
  final fitted = Path();
  Offset? previous;
  for (var i = 0; i <= steps; i++) {
    final t = stroke.getTangentForOffset(stroke.length * i / steps);
    if (t == null) return stroke;
    final normal = Offset(-t.vector.dy, t.vector.dx) * (em / 80);
    bool inside(int j) => glyph.contains(t.position + normal * j.toDouble());
    int? hit;
    for (var j = 0; j <= 9; j++) {
      if (inside(j)) {
        hit = j;
        break;
      }
      if (j > 0 && inside(-j)) {
        hit = -j;
        break;
      }
    }
    var delta = Offset.zero;
    if (hit != null) {
      var lo = hit, hi = hit;
      while (lo > -14 && inside(lo - 1)) {
        lo--;
      }
      while (hi < 14 && inside(hi + 1)) {
        hi++;
      }
      delta = normal * ((lo + hi) / 2).clamp(-9.0, 9.0);
    }
    final offset = Offset.lerp(previous ?? delta, delta, .55)!;
    previous = offset;
    final point = t.position + offset;
    if (i == 0) {
      fitted.moveTo(point.dx, point.dy);
    } else {
      fitted.lineTo(point.dx, point.dy);
    }
  }
  return fitted.computeMetrics().firstOrNull ?? stroke;
}
