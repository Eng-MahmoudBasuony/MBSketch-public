import 'dart:typed_data';
import 'dart:ui';

/// Thin a bounded binary copy of each shaped outline with the two substeps
/// of Zhang-Suen. Only the nib guide uses this grid. Ink stays vector.
List<PathMetric> glyphCenterlines(Path glyph, Rect bounds, double em) {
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
