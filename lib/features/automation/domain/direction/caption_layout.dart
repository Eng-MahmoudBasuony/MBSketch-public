import 'dart:math' as math;
import 'dart:ui';

import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/artwork_placement.dart';
import '../../../../core/rendering/timeline.dart';
import 'caption_space.dart';
import 'semantic_scene_graph.dart';

const captionMargin = .018;

/// Rank a small set of placements by wrist clearance, readable letter height
/// and distance from the original subject. Never reduce the original ink.
Graphic composeCaption(
  GraphicPlan layer,
  Size size,
  List<CaptionSpace> shapes,
  List<Graphic> nodes,
  bool hand, {
  double? rowTop,
  LabelTarget? targetCenter,
}) {
  final g = layer.graphic;
  final art = layer.artwork;
  final letter = art.letterHeight;
  if (letter == null || letter <= 0 || art.writing == null) return g;
  final fit = placedArtwork(g, art.size);
  final box = g.rect;
  final unit = size.shortestSide;
  final gap = unit * captionMargin;
  final safe = (Offset.zero & size).deflate(gap);
  final subject = captionSubject(box, shapes);
  final top = box.bottom < size.height * .25;
  final centered = (box.center.dx - size.width / 2).abs() < unit * .06;
  final x = subject?.center.dx ?? (centered ? size.width / 2 : box.center.dx);
  final height = letter * fit.scale;
  final target = unit * (top ? .078 : .064);
  final boost = (target / height).clamp(1.0, 1.17);
  final reserve = hand ? unit * .31 : gap;
  var best = g;
  var score = double.infinity;

  for (final factor in {boost, 1.0}) {
    final ink = fit.size * factor;
    final w = ink.width, h = ink.height;
    final cx = x.clamp(0.0, size.width);
    final cy = box.center.dy;
    final preferred = targetCenter?.call(ink);
    final points = <Offset>{
      ?preferred,
      // A curved outline may block the closest point beside the owner.
      if (preferred != null && (preferred.dx - cx).abs() > w / 2)
        for (var step = 1; step <= 4; step++)
          preferred.translate((preferred.dx - cx).sign * gap * step, 0),
      Offset(cx, cy),
      if (rowTop != null) Offset(cx, rowTop + h / 2),
      Offset(box.center.dx, cy),
      if (!top &&
          box.bottom > size.height - reserve &&
          box.bottom - size.height + reserve <= box.height * 1.5)
        Offset(cx, size.height - reserve - h / 2),
      if (subject != null) ...[
        Offset(cx, subject.bottom + gap * 1.6 + h / 2),
        Offset(subject.right + gap * 1.6 + w / 2, subject.center.dy),
        Offset(subject.left - gap * 1.6 - w / 2, subject.center.dy),
      ],
    };
    for (final center in points) {
      final rect = Rect.fromCenter(center: center, width: w, height: h);
      if (safe.intersect(rect) != rect) continue;
      final area = rect.inflate(gap);
      if (nodes.any(
            (n) => n.id != g.id && n.text != null && n.rect.overlaps(area),
          ) ||
          shapes.any((shape) => shape.crosses(area))) {
        continue;
      }
      final deficit = math.max(0.0, rect.bottom + reserve - size.height);
      final cost =
          (preferred == null ? 0 : (center - preferred).distance * 1.2) +
          deficit * 5 +
          (rowTop == null ? 0 : (rect.top - rowTop).abs() * 2) +
          (center - box.center).distance * .45 +
          (center.dx - x).abs() * .53 +
          math.max(0.0, target - height * factor) * 7;
      if (cost >= score) continue;
      score = cost;
      best = g.copyWith(x: rect.left, y: rect.top, width: w, height: h);
    }
  }
  return best;
}
