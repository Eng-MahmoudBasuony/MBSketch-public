import 'dart:ui';

import '../document/domain/project.dart';
import 'arabic_dots.dart';
import 'contour_ink.dart';
import 'glyph_centerlines.dart';
import 'letter_strokes.dart';

/// HarfBuzz already positions the joined forms in logical reading order.
/// Empty outlines delimit words. Keep holes and overlapping parts together,
/// but defer the font's detached dots until the word body is down.
InkMotion? arabicMotion(
  List<({int cluster, Path path, bool mark, TextFormatRun style})> shapes,
  String text,
  Offset origin,
  double em,
  List<WritingLine> lines, {
  bool embeddedLatin = false,
  bool embeddedArabic = false,
}) {
  if (!em.isFinite || em <= 0) return null;
  final motion = InkMotionBuilder();
  final dots = <(Path, TextFormatRun)>[];
  final marks = <(Path, TextFormatRun)>[];
  int rightFirst((Path, TextFormatRun) a, (Path, TextFormatRun) b) =>
      b.$1.getBounds().center.dx.compareTo(a.$1.getBounds().center.dx);
  void tap(Path dot, TextFormatRun style) {
    final box = dot.getBounds();
    final center = box.center;
    final stroke = Path()
      ..moveTo(center.dx, center.dy - box.height * .23)
      ..lineTo(center.dx, center.dy + box.height * .23);
    if (!box.isEmpty) {
      motion.add(
        stroke.computeMetrics().single,
        box.width,
        glyph: dot,
        tap: true,
        color: style.color,
      );
    }
  }

  void finishWord() {
    dots.sort(rightFirst);
    for (final (dot, style) in dots) {
      tap(dot, style);
    }
    dots.clear();
    // Marks use their own shaped offsets (including stacked shadda/vowels).
    // Preserve counters such as sukun and never put ink between marks.
    marks.sort(rightFirst);
    for (final (mark, style) in marks) {
      final strokes = glyphCenterlines(mark, mark.getBounds(), em);
      if (strokes.isEmpty) tap(mark, style);
      for (final stroke in strokes) {
        motion.add(
          stroke,
          em * (style.bold ? .11 : .08),
          glyph: mark,
          color: style.color,
        );
      }
    }
    marks.clear();
  }

  // Clusters are in logical order, but the outlines already have their
  // final bidi positions. Do not mirror the embedded English run.
  for (final (index, shape) in shapes.indexed) {
    final style = shape.style;
    var glyph = shape.path.shift(-origin);
    final box = glyph.getBounds();
    if (box.isEmpty) {
      finishWord();
      continue;
    }
    final start = shape.cluster;
    final code = text.codeUnitAt(start);
    if (code < 128) {
      finishWord();
      final end = index + 1 < shapes.length
          ? shapes[index + 1].cluster
          : text.length;
      if (end <= start ||
          !appendLetter(
            motion,
            text.substring(start, end).trimRight(),
            glyph,
            em,
            style,
            embedded: embeddedLatin,
          )) {
        return null;
      }
      continue;
    }
    // Noto Sans Arabic emits dot groups as separate glyphs. Never split a
    // counter out of a letter merely because the counter is dot-sized.
    if (box.height <= em * .31 && box.width <= em * .48) {
      final parts = [
        for (final m in glyph.computeMetrics())
          m.extractPath(0, m.length)..close(),
      ];
      if (parts.isNotEmpty &&
          parts.length <= 3 &&
          parts.every((path) {
            final b = path.getBounds();
            return b.longestSide < em * .17 &&
                b.shortestSide > em * .065 &&
                b.shortestSide / b.longestSide > .78;
          })) {
        dots.addAll(parts.map((p) => (p, style)));
        continue;
      }
    }
    if (shape.mark && box.longestSide < em * .5) {
      marks.add((glyph, style));
      continue;
    }
    if (embeddedArabic && 'بتثجخذزشضظغفقنيئة'.contains(text[start])) {
      final detached = <Path>[];
      glyph = detachArabicDots(glyph, em, detached);
      dots.addAll(detached.map((p) => (p, style)));
    }
    final strokes = glyphCenterlines(glyph, glyph.getBounds(), em);
    if (strokes.isEmpty) return null;
    for (final line in strokes) {
      motion.add(
        line,
        em * (style.bold ? .205 : .15),
        glyph: glyph,
        color: style.color,
      );
    }
  }
  finishWord();
  return finishWriting(motion, lines, origin);
}
