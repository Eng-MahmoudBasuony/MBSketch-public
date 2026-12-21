import 'dart:ui';

import '../../../../core/document/domain/board_action.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/graphic_transform.dart';

Iterable<Scene> placeLabel(
  Scene scene,
  Graphic g,
  Graphic? obstacle,
  Size size,
  String code,
) sync* {
  if (g.text == null ||
      g.groupId != null ||
      g.rotation != 0 ||
      g.preDrawn ||
      g.isGeneratedSpeechEmphasis ||
      scene.graphics.any(
        (n) => n.route != null || n.sourceJson['FlutterConnection'] != null,
      )) {
    return;
  }
  final board = Offset.zero & size;
  final safe = board.deflate(size.shortestSide * .015);
  final gap = size.shortestSide * .02;
  final box = g.rect;
  if (box.width > safe.width || box.height > safe.height) return;
  if (code == 'textOutsideBoard') {
    if (board.intersect(box) == box) return;
  } else if (obstacle == null ||
      obstacle == g ||
      !box.inflate(gap).overlaps(obstacle.rect)) {
    return;
  }
  final offsets = <Offset>{box.topLeft};
  if (obstacle != null) {
    final other = graphicBounds(obstacle);
    offsets.addAll([
      Offset(g.x, other.top - box.height - gap),
      Offset(g.x, other.bottom + gap),
      Offset(other.left - box.width - gap, g.y),
      Offset(other.right + gap, g.y),
    ]);
  }
  final points = offsets
      .map(
        (p) => Offset(
          p.dx.clamp(safe.left, safe.right - box.width),
          p.dy.clamp(safe.top, safe.bottom - box.height),
        ),
      )
      .toSet()
      .toList();
  double distance(Offset p) => (p - box.topLeft).distance;
  points.sort((a, b) => distance(a).compareTo(distance(b)));
  if (code == 'textOutsideBoard') {
    final aligned = _alignWithSubject(scene, box, points.first, gap);
    if (aligned != null &&
        safe.intersect(aligned & box.size) == (aligned & box.size)) {
      points.insert(0, aligned);
    }
  }
  for (final p in points) {
    if (distance(p) < .001) continue;
    final target = p & box.size;
    if (scene.graphics.any(
      (n) =>
          n != g &&
          n.visible &&
          target.inflate(gap - .001).overlaps(graphicBounds(n)),
    )) {
      continue;
    }
    yield scene.copyWith(
      graphics: [
        for (final n in scene.graphics)
          n == g ? g.copyWith(x: p.dx, y: p.dy) : n,
      ],
    );
  }
}

// Only snap a horizontally clipped caption when a single nearby illustration
// sits directly above the recovered label. Collision checks still apply.
Offset? _alignWithSubject(Scene scene, Rect box, Offset recovered, double gap) {
  if (recovered.dy != box.top || recovered.dx == box.left) return null;
  final center = recovered.dx + box.width / 2;
  double? match;
  for (final item in scene.graphics) {
    if (!item.visible || item.text != null || item.rotation != 0) continue;
    final subject = graphicBounds(item);
    final separation = box.top - subject.bottom;
    if (separation < gap ||
        separation > box.height * 1.5 ||
        subject.width > box.width * 2 ||
        subject.width < box.width * .5 ||
        (subject.center.dx - center).abs() > box.width * .35) {
      continue;
    }
    if (match != null) return null;
    match = subject.center.dx;
  }
  return match == null ? null : Offset(match - box.width / 2, box.top);
}
