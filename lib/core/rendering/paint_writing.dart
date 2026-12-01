import 'dart:ui';

import 'text/text_direction.dart';

/// Source-relative writing geometry, never replacement text or artwork.
class PaintWritingSpan {
  const PaintWritingSpan(this.bounds, this.direction);
  final Rect bounds;
  final TextDirection direction;
  Map<String, Object> toJson() => {
    'bounds': [bounds.left, bounds.top, bounds.width, bounds.height],
    'direction': direction.name,
  };
}

class PaintWritingLine extends PaintWritingSpan {
  PaintWritingLine(super.bounds, super.direction, List<PaintWritingSpan> spans)
    : spans = List.unmodifiable(spans);
  final List<PaintWritingSpan> spans;
  @override
  Map<String, Object> toJson() => {
    ...super.toJson(),
    'spans': [for (final span in spans) span.toJson()],
  };
}

const paintWritingAttribute = 'data-mbsketch-writing';
const maxPaintWritingLines = 64;
const maxPaintWritingSpans = 64;
const maximumPaintWritingEncodedLength = 1024 * 1024;
const _minimumRecognitionConfidence = .3;

Rect? _bounds(Object? value) {
  if (value is! List ||
      value.length != 4 ||
      value.any((n) => n is! num || !n.isFinite)) {
    return null;
  }
  final r = Rect.fromLTWH(
    (value[0] as num).toDouble(),
    (value[1] as num).toDouble(),
    (value[2] as num).toDouble(),
    (value[3] as num).toDouble(),
  );
  return !r.isEmpty &&
          r.left >= 0 &&
          r.top >= 0 &&
          r.right <= 1 &&
          r.bottom <= 1
      ? r
      : null;
}

/// Validate the optional persisted format atomically. Old/invalid metadata
/// retains the legacy reveal; it can never change the completed illustration.
List<PaintWritingLine> readPaintWriting(Object? value) {
  if (value is! Map || value['version'] != 1) return const [];
  final lines = value['lines'];
  if (lines is! List || lines.length > maxPaintWritingLines) return const [];
  final result = <PaintWritingLine>[];
  PaintWritingSpan? span(Object? value) {
    if (value is! Map) return null;
    final r = _bounds(value['bounds']);
    final direction = value['direction'];
    if (r == null || !['rtl', 'ltr'].contains(direction)) return null;
    return PaintWritingSpan(
      r,
      direction == 'rtl' ? TextDirection.rtl : TextDirection.ltr,
    );
  }

  for (final raw in lines) {
    final line = span(raw);
    if (line == null || raw is! Map) return const [];
    final words = raw['spans'];
    if (words is! List ||
        words.isEmpty ||
        words.length > maxPaintWritingSpans) {
      return const [];
    }
    final spans = <PaintWritingSpan>[];
    for (final word in words) {
      final s = span(word);
      if (s == null ||
          !line.bounds.inflate(.001).contains(s.bounds.topLeft) ||
          !line.bounds.inflate(.001).contains(s.bounds.bottomRight)) {
        return const [];
      }
      spans.add(s);
    }
    result.add(PaintWritingLine(line.bounds, line.direction, spans));
  }
  return List.unmodifiable(result);
}

Map<String, Object> paintWritingJson(List<PaintWritingLine> lines) => {
  'version': 1,
  'lines': [for (final line in lines) line.toJson()],
};

/// Native recognition supplies text only to identify Unicode direction. Keep
/// actual source pixels and use measured word boxes for Latin/number islands.
List<PaintWritingLine> paintWritingFromRecognition(Object? value) {
  if (value is! List || value.length > maxPaintWritingLines) return const [];
  final lines = <PaintWritingLine>[];
  for (final raw in value) {
    if (raw is! Map) continue;
    final text = raw['text'], confidence = raw['confidence'];
    final bounds = _bounds(raw['rect']);
    final words = raw['words'];
    if (text is! String ||
        text.length > 4096 ||
        bounds == null ||
        confidence is! num ||
        !confidence.isFinite ||
        confidence < _minimumRecognitionConfidence ||
        confidence > 1 ||
        words is! List ||
        words.isEmpty ||
        words.length > maxPaintWritingSpans) {
      continue;
    }
    final spans = <PaintWritingSpan>[];
    var valid = true;
    for (final word in words) {
      if (word is! Map ||
          word['text'] is! String ||
          (word['text'] as String).isEmpty) {
        valid = false;
        break;
      }
      final rect = _bounds(word['rect']);
      if (rect == null) {
        valid = false;
        break;
      }
      spans.add(
        PaintWritingSpan(rect, paragraphDirection(word['text'] as String)),
      );
    }
    if (!valid || !spans.any((s) => s.direction == TextDirection.rtl)) continue;
    final line = PaintWritingLine(bounds, paragraphDirection(text), spans);
    final verified = readPaintWriting(paintWritingJson([line]));
    lines.addAll(verified);
  }
  return List.unmodifiable(lines);
}

/// Permute only recognized lettering within its existing contour slots. Other
/// objects, frames and the legacy spatial order remain authoritative.
({List<int> order, Set<int> rtl}) orderPaintWriting(
  List<Rect> contours,
  Size size,
  List<PaintWritingLine> lines,
) {
  final order = List.generate(contours.length, (i) => i);
  final rtl = <int>{}, claimed = <int>{};
  Rect pixels(Rect r) => Rect.fromLTWH(
    r.left * size.width,
    r.top * size.height,
    r.width * size.width,
    r.height * size.height,
  );
  for (final line in lines) {
    final spans = [...line.spans]
      ..sort(
        (a, b) => line.direction == TextDirection.rtl
            ? b.bounds.right.compareTo(a.bounds.right)
            : a.bounds.left.compareTo(b.bounds.left),
      );
    final assigned = <int, int>{};
    final wordBounds = [for (final span in spans) pixels(span.bounds)];
    final paddedWords = [
      for (final word in wordBounds) word.inflate(word.height * .12),
    ];
    final lineBounds = pixels(line.bounds);
    final paddedLine = lineBounds.inflate(lineBounds.height * .12);
    for (var i = 0; i < contours.length; i++) {
      if (claimed.contains(i)) continue;
      final contour = contours[i];
      if (!contour.overlaps(paddedLine)) continue;
      var best = .65, chosen = -1;
      for (var j = 0; j < spans.length; j++) {
        // Include detached dots/antialiasing close to the measured lettering,
        // while rejecting a large enclosing folder or frame contour.
        final padded = paddedWords[j];
        final overlap = contour.intersect(padded);
        final area = contour.width * contour.height;
        final coverage = area > 0 && !overlap.isEmpty
            ? overlap.width * overlap.height / area
            : padded.contains(contour.center)
            ? 1.0
            : 0.0;
        if (coverage > best) {
          best = coverage;
          chosen = j;
        }
      }
      if (chosen >= 0) assigned[i] = chosen;
    }
    final slots = assigned.keys.toList()..sort();
    final sorted = [...slots]
      ..sort((a, b) {
        final word = assigned[a]!.compareTo(assigned[b]!);
        if (word != 0) return word;
        final direction = spans[assigned[a]!].direction;
        final horizontal = direction == TextDirection.rtl
            ? contours[b].right.compareTo(contours[a].right)
            : contours[a].left.compareTo(contours[b].left);
        return horizontal != 0 ? horizontal : a.compareTo(b);
      });
    for (var i = 0; i < slots.length; i++) {
      order[slots[i]] = sorted[i];
    }
    for (final entry in assigned.entries) {
      claimed.add(entry.key);
      if (spans[entry.value].direction == TextDirection.rtl) rtl.add(entry.key);
    }
  }
  return (order: order, rtl: rtl);
}
