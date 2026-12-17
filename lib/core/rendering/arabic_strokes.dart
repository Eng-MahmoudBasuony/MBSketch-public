import 'dart:typed_data';
import 'dart:ui';

import '../document/domain/project.dart';
import 'contour_ink.dart';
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
      final strokes = _centerlines(mark, mark.getBounds(), em);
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
      glyph = _detachDots(glyph, em, detached);
      dots.addAll(detached.map((p) => (p, style)));
    }
    final strokes = _centerlines(glyph, glyph.getBounds(), em);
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

/// Thin a bounded binary copy of each shaped outline with the two substeps
/// of Zhang-Suen. Only the nib guide uses this grid. Ink stays vector.
List<PathMetric> _centerlines(Path glyph, Rect bounds, double em) {
  final unit = em / 48;
  final w = (bounds.width / unit).ceil() + 4,
      h = (bounds.height / unit).ceil() + 4;
  if (w > 128 || h > 128) return const [];
  final ink = Uint8List(w * h);
  Offset point(int i) =>
      bounds.topLeft + Offset((i % w - 1.5) * unit, (i ~/ w - 1.5) * unit);
  final active = <int>{};
  for (int y = 2; y < h - 2; y++) {
    for (int x = 2; x < w - 2; x++) {
      final i = y * w + x;
      if (glyph.contains(point(i))) {
        ink[i] = 1;
        active.add(i);
      }
    }
  }
  final offsets = [-w, -w + 1, 1, w + 1, w, w - 1, -1, -w - 1];
  bool changed;
  do {
    changed = false;
    for (final pass in [0, 1]) {
      final remove = <int>[];
      for (final i in active) {
        final n = ink[i - w], e = ink[i + 1], s = ink[i + w], west = ink[i - 1];
        if (pass == 0 ? e * s * (n + west) != 0 : n * west * (e + s) != 0) {
          continue;
        }
        var neighbors = 0, rises = 0, prev = ink[i + offsets.last];
        for (final offset in offsets) {
          final v = ink[i + offset];
          neighbors += v;
          if (v > prev) rises++;
          prev = v;
        }
        if (neighbors >= 2 && neighbors <= 6 && rises == 1) remove.add(i);
      }
      if (remove.isNotEmpty) changed = true;
      for (final i in remove) {
        active.remove(i);
        ink[i] = 0;
      }
    }
  } while (changed);

  // Follow each branch from the right, favoring continuous tangents at
  // junctions. Disconnected branches require a pen lift, never a chord.
  final result = <PathMetric>[];
  while (active.isNotEmpty) {
    int score(int i) {
      final end = offsets.where((d) => ink[i + d] != 0).length == 1;
      return (end ? w * h : 0) + (i % w) * h - i ~/ w;
    }

    var cursor = active.reduce((a, b) => score(a) >= score(b) ? a : b);
    final points = <Offset>[];
    Offset? direction;
    while (active.remove(cursor)) {
      ink[cursor] = 0;
      final current = point(cursor);
      points.add(current);
      int? next;
      var best = double.negativeInfinity;
      for (final offset in offsets) {
        final j = cursor + offset;
        if (ink[j] == 0) continue;
        final delta = point(j) - current;
        final axis = direction ?? const Offset(-1, .25);
        final alignment =
            (delta.dx * axis.dx + delta.dy * axis.dy) / delta.distance;
        if (alignment > best) {
          best = alignment;
          next = j;
        }
      }
      if (next == null) break;
      direction = point(next) - current;
      cursor = next;
    }
    if (points.length < 2) continue;
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (int k = 1; k < points.length - 1; k++) {
      final mid = (points[k] + points[k + 1]) * .5;
      path.quadraticBezierTo(points[k].dx, points[k].dy, mid.dx, mid.dy);
    }
    path.lineTo(points.last.dx, points.last.dy);
    result.addAll(path.computeMetrics());
  }
  return result;
}

// Some faces put the dots in the base glyph, even joining pairs into one
// contour. A counter intersects the filled outer contour, a detached dot
// does not. Bounding boxes alone overlap on curved letters such as ت.
Path _detachDots(Path glyph, double em, List<Path> dots) {
  final parts = [
    for (final m in glyph.computeMetrics()) m.extractPath(0, m.length)..close(),
  ];
  if (parts.length < 2 || parts.length > 12) return glyph;
  final body = Path()..fillType = glyph.fillType;
  final detached = <Path>[];
  for (final part in parts) {
    final b = part.getBounds();
    if (b.height < em * .19 &&
        b.width < em * .29 &&
        b.shortestSide > em * .045 &&
        b.width >= b.height * .65 &&
        b.width <= b.height * 2.1 &&
        !parts.any(
          (other) =>
              other != part &&
              b.overlaps(other.getBounds()) &&
              Path.combine(
                PathOperation.intersect,
                part,
                other,
              ).computeMetrics().isNotEmpty,
        )) {
      detached.add(part);
    } else {
      body.addPath(part, Offset.zero);
    }
  }
  if (detached.isEmpty || body.getBounds().isEmpty) return glyph;
  dots.addAll(detached);
  return body;
}
