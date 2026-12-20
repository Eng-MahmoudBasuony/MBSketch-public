import 'dart:ui';

import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/artwork_placement.dart';
import '../../../../core/rendering/graphic_transform.dart';
import '../../../../core/rendering/pen_pacing.dart';
import '../../../../core/rendering/trace_finish.dart';
import 'outline_svg.dart';
import 'trace_part.dart';
import 'local_parts.dart';

/// Give each object its own selection bounds, including rotated sources.
Graphic placedPart(
  Graphic source,
  TracePart part,
  Size viewport,
  String color,
  String? finish,
  String id,
) {
  final points = <Offset>[];
  for (final path in part.paths) {
    final xy = path
        .split(RegExp(r'\s+'))
        .map(double.tryParse)
        .whereType<double>()
        .toList();
    for (var i = 0; i < xy.length; i += 2) {
      points.add(Offset(xy[i], xy[i + 1]));
    }
  }
  final placement = placedArtwork(source, viewport);
  final scale = placement.scale;
  final width = (2.4 / scale).clamp(.8, 5.0);
  final bounds = pointBounds(points).inflate(width);
  final x = bounds.left.floor(), y = bounds.top.floor();
  final w = bounds.right.ceil() - x, h = bounds.bottom.ceil() - y;
  final local = Offset(x + w / 2, y + h / 2) * scale;
  final center = rotatePoint(
    source.rect.topLeft + placement.offset + local,
    source.rect.center,
    source.rotation,
  );
  return Graphic(
    id: id,
    name: part.name,
    x: center.dx - w * scale / 2,
    y: center.dy - h * scale / 2,
    width: w * scale,
    height: h * scale,
    rotation: source.rotation,
    svg: strokeSvg(part.paths, w, h, color, width, left: x, top: y),
    sourceJson: {penPacingKey: true, traceOwnerKey: ?finish},
  );
}
