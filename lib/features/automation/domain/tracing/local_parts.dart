import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'ink_contours.dart';
import 'outline_svg.dart';
import 'trace_part.dart';

typedef Region = ({Rect bounds, List<String> paths});

List<TracePart> pixelParts((Uint8List, int, int, int, int) input) {
  final (rgba, w, h, limit, maxParts) = input;
  final loops = inkContours(rgba, w, h, limit);
  return groupParts([
    for (final loop in loops)
      (bounds: pointBounds(loop), paths: outlinePaths([loop])),
  ], maxParts);
}

Rect pointBounds(Iterable<Offset> points) => points
    .map((p) => Rect.fromPoints(p, p))
    .reduce((a, b) => a.expandToInclude(b));

/// Keep inner contours with their parent. Retain small details even when
/// the number of editable regions is constrained by the available frames.
List<TracePart> groupParts(List<Region> source, int maxParts) {
  final groups = <Region>[];
  double area(Rect r) => math.max(1, r.width) * math.max(1, r.height);
  source.sort((a, b) => area(b.bounds).compareTo(area(a.bounds)));
  for (final region in source) {
    final bounds = region.bounds;
    var best = -1;
    var distance = double.infinity;
    for (final (i, g) in groups.indexed) {
      final overlap = g.bounds.inflate(2).intersect(bounds.inflate(1));
      final near = !overlap.isEmpty && area(overlap) >= area(bounds) * .7;
      final d = (bounds.center - g.bounds.center).distanceSquared;
      if ((near || groups.length >= maxParts) && d < distance) {
        best = i;
        distance = d;
      }
    }
    if (best < 0) {
      groups.add(region);
      continue;
    }
    final old = groups[best];
    groups[best] = (
      bounds: old.bounds.expandToInclude(bounds),
      paths: [...old.paths, ...region.paths],
    );
  }
  groups.sort((a, b) => a.bounds.left.compareTo(b.bounds.left));
  return [
    for (final (i, g) in groups.indexed) (name: '${i + 1}', paths: g.paths),
  ];
}
