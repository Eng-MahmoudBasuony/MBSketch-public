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
