import 'dart:ui';

import '../drawing_style.dart';
import '../validated_path.dart';

/// One bounded command sequence per editable stroke, in drawing order.
(String, int) guidedOutline(
  Object? raw,
  int limit,
  int height,
  String color,
  double width,
) {
  const invalid = EditFailure('INVALID_TRACE_GUIDE');
  if (raw is! List || raw.isEmpty || raw.length > limit) throw invalid;
  final paths = <String>[];
  for (final path in raw) {
    if (path is! String ||
        path.length > 1200 ||
        'M'.allMatches(path).length != 1 ||
        path.contains('Z') && !path.endsWith('Z')) {
      throw invalid;
    }
    validatePath(path, 960, height.toDouble());
    paths.add(path);
  }
  return (strokeSvg(paths, 960, height, color, width), paths.length);
}

String strokeSvg(
  List<String> paths,
  int w,
  int h,
  String color,
  double width, {
  int left = 0,
  int top = 0,
}) {
  final svg = StringBuffer(
    '<svg xmlns="http://www.w3.org/2000/svg" width="$w" height="$h" viewBox="$left $top $w $h" data-mbsketch-reveal="centerline" data-mbsketch-viewport="source">',
  );
  for (final path in paths) {
    svg.write(
      '<path d="$path" fill="none" stroke="$color" stroke-width="$width" stroke-linecap="round" stroke-linejoin="round"/>',
    );
  }
  return (svg..write('</svg>')).toString();
}

/// Start with the largest form. Rotate each remaining loop so the pen
/// lands on its nearest point without adding a connecting mark.
String outlineSvg(
  List<List<Offset>> loops,
  int w,
  int h,
  String color,
  double width,
) {
  return strokeSvg(outlinePaths(loops), w, h, color, width);
}

List<String> outlinePaths(List<List<Offset>> loops) {
  final remaining = [...loops];
  final paths = <String>[];
  var tip = loops.first.first;
  while (remaining.isNotEmpty) {
    var best = double.infinity, index = 0, start = 0;
    for (final (i, loop) in remaining.indexed) {
      for (final (j, point) in loop.indexed) {
        final distance = (point - tip).distanceSquared;
        if (distance < best) {
          best = distance;
          index = i;
          start = j;
        }
      }
    }
    final loop = remaining.removeAt(index);
    final points = [...loop.skip(start), ...loop.take(start)];
    tip = (points.last + points.first) / 2;
    final path = StringBuffer('M ${_xy(tip)}');
    for (var i = 0; i < points.length; i++) {
      final a = points[i], b = points[(i + 1) % points.length];
      path.write(' Q ${_xy(a)} ${_xy((a + b) / 2)}');
    }
    paths.add('$path Z');
  }
  return paths;
}

String _xy(Offset p) => '${p.dx.toStringAsFixed(2)} ${p.dy.toStringAsFixed(2)}';
