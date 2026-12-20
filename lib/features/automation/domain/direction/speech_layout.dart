import 'dart:math';
import 'dart:ui';

import '../../../../core/document/domain/board_action.dart';
import '../../../../core/document/domain/project.dart';
import 'speech_relations.dart';

Iterable<Rect> _subtract(Rect area, Rect obstacle) sync* {
  if (!area.overlaps(obstacle)) {
    yield area;
    return;
  }
  final r = area.intersect(obstacle);
  yield Rect.fromLTRB(area.left, area.top, area.right, r.top);
  yield Rect.fromLTRB(area.left, r.bottom, area.right, area.bottom);
  yield Rect.fromLTRB(area.left, area.top, r.left, area.bottom);
  yield Rect.fromLTRB(r.right, area.top, area.right, area.bottom);
}

List<Rect> _spaces(Rect area, Iterable<Rect> obstacles) {
  var spaces = [area];
  for (final obstacle in obstacles) {
    final candidates =
        {
            for (final space in spaces)
              for (final r in _subtract(space, obstacle))
                if (r.width > 24 && r.height > 24) r,
          }.toList()
          ..sort((a, b) => (b.width * b.height).compareTo(a.width * a.height));
    spaces = candidates.take(48).toList();
  }
  return spaces;
}

/// Place requests before responses, with attributes beside their parent.
/// Carried graphics and unrelated content reserve their original rectangles.
List<Graphic>? placeSpeechNodes(
  List<Graphic> graphics,
  List<SpeechLink> links,
  Size canvas, {
  Set<String> anchors = const {},
}) {
  final nodes = {
    for (final e in links) ...[e.from, e.to],
  };
  final fixed = nodes
      .where((i) => graphics[i].carried || anchors.contains(graphics[i].id))
      .toList();
  final moving = nodes.difference(fixed.toSet());
  if (moving.isEmpty) return graphics;
  final rank = <int, int>{};
  for (final e in links) {
    rank.putIfAbsent(e.from, () => 0);
    rank.putIfAbsent(e.to, () => rank[e.from]! + 1);
  }
  final pinned = fixed.length == 2;
  final columns = <int, List<int>>{};
  for (final i in moving) {
    final key = pinned ? 0 : rank[i]!;
    final group = columns.putIfAbsent(key, () => []);
    final parent = links.where((e) => e.to == i).firstOrNull?.from;
    if (pinned && group.contains(parent) && !links.any((e) => e.from == i)) {
      group.insert(group.indexOf(parent!), i);
    } else {
      group.add(i);
    }
  }
  final groups = [for (final k in columns.keys.toList()..sort()) columns[k]!];
  final reserved = [
    for (final (i, g) in graphics.indexed)
      if (!moving.contains(i)) g.rect,
  ];
  final bounds = (Offset.zero & canvas).deflate(16);
  final spaces = _spaces(bounds, reserved);
  if (pinned) {
    final a = graphics[fixed.first].rect, b = graphics[fixed.last].rect;
    final gap = Rect.fromLTRB(
      min(a.right, b.right),
      bounds.top,
      max(a.left, b.left),
      bounds.bottom,
    );
    if (gap.width > 0) spaces.insertAll(0, _spaces(gap, reserved));
  }
  for (final space in spaces) {
    for (final vertical in [
      space.height > space.width && !pinned,
      space.height <= space.width || pinned,
    ]) {
      final positions = _pack(groups, graphics, space, vertical);
      if (positions == null) continue;
      return [
        for (final (i, g) in graphics.indexed)
          if (positions[i] case final p?) g.copyWith(x: p.dx, y: p.dy) else g,
      ];
    }
  }
  return null;
}

Map<int, Offset>? _pack(
  List<List<int>> groups,
  List<Graphic> graphics,
  Rect area,
  bool vertical,
) {
  double width(int i) => vertical ? graphics[i].height : graphics[i].width;
  double height(int i) => vertical ? graphics[i].width : graphics[i].height;
  final w = vertical ? area.height : area.width,
      h = vertical ? area.width : area.height;
  final widths = [for (final group in groups) group.map(width).reduce(max)];
  final free = w - widths.reduce((a, b) => a + b);
  if (free < 20 + 64 * (groups.length - 1)) return null;
  final gap = free / (groups.length == 1 ? 2 : groups.length);
  var x = groups.length == 1 ? gap : gap / 2;
  final result = <int, Offset>{};
  for (final (k, group) in groups.indexed) {
    final spare = h - group.map(height).reduce((a, b) => a + b);
    if (spare < 20 + 32 * (group.length - 1)) return null;
    final step = group.length == 1
        ? 0.0
        : min(64.0, (spare - 20) / (group.length - 1));
    var y = (spare - step * (group.length - 1)) / 2;
    for (final i in group) {
      final left = x + (widths[k] - width(i)) / 2;
      result[i] = area.topLeft + (vertical ? Offset(y, left) : Offset(left, y));
      y += height(i) + step;
    }
    x += widths[k] + gap;
  }
  return result;
}
