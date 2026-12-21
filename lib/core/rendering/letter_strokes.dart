import 'dart:math' as math;
import 'dart:ui';

import 'package:path_drawing/path_drawing.dart';
import 'package:vector_math/vector_math_64.dart';

import '../document/domain/project.dart';
import 'contour_ink.dart';

part 'writing_guide.dart';
part 'latin_paths.dart';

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
  final strokes = guide.transform(matrix.storage).computeMetrics().toList();
  final dotted = const {'i', 'j', 'fi', 'ffi'}.contains(letter);
  for (final stroke in strokes) {
    motion.add(
      embedded || style.italic ? _fitStroke(stroke, glyph, em) : stroke,
      width,
      glyph: glyph,
      tap: dotted && identical(stroke, strokes.last),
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
