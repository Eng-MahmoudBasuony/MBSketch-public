import 'dart:math' as math;
import 'dart:ui';

import 'motion_geometry.dart';
import 'packet_timing.dart';

MotionDraw? orbit(
  InkGeometry body,
  InkGeometry route,
  InkGeometry primary,
  double turns,
) {
  final path = route.lines.singleOrNull;
  if (path == null ||
      path.length <= 0 ||
      body.bounds.width >= route.bounds.width / 2 ||
      (route.point(path, 0) - route.point(path, 1)).distance > 5) {
    return null;
  }
  final center = body.bounds.center;
  // Size once for the tightest passage to avoid pulsing near the primary.
  final outline = primary.lines.singleOrNull;
  if (outline == null ||
      outline.length <= 0 ||
      !route.bounds.contains(primary.bounds.center)) {
    return null;
  }
  final samples = [for (var i = 0; i < 90; i++) primary.point(outline, i / 90)];
  var clearance = double.infinity;
  var nearest = double.infinity, phase = 0.0;
  for (var i = 0; i < 180; i++) {
    final point = route.point(path, i / 180);
    final distance = (point - center).distance;
    for (final edge in samples) {
      clearance = math.min(clearance, (point - edge).distanceSquared);
    }
    if (distance < nearest) {
      nearest = distance;
      phase = i / 180;
    }
  }
  final scale = math.min(
    1.0,
    2 * (math.sqrt(clearance) - 6) / body.bounds.longestSide,
  );
  if (nearest > body.bounds.shortestSide || scale < .5) return null;
  return (canvas, t) {
    final u = t - math.sin(2 * math.pi * t) / (2 * math.pi) * .65;
    final point = route.point(path, (phase + u * turns) % 1);
    final blend = ease((turns == 1 ? math.min(t, 1 - t) : t) * 10);
    final position = Offset.lerp(center, point, blend)!;
    canvas.save();
    canvas.translate(position.dx, position.dy);
    canvas.scale(1 - (1 - scale) * blend);
    body.paint(canvas, -center);
    canvas.restore();
  };
}

/// The packet crosses the shaft, never the arrowhead wings.
MotionDraw? packet(
  InkGeometry source,
  InkGeometry target,
  InkGeometry route,
  PacketTiming trip,
) {
  if (route.lines.length != 2) return null;
  final shaft = route.lines.first;
  if (shaft.length <= 0) return null;
  final a = source.bounds.center, b = target.bounds.center;
  final first = route.point(shaft, 0), last = route.point(shaft, 1);
  if ((first - a).distance > source.bounds.longestSide ||
      (last - b).distance > target.bounds.longestSide) {
    return null;
  }
  final size =
      math.min(source.bounds.shortestSide, target.bounds.shortestSide) * .32;
  final lead = (first - a).distance, span = shaft.length * route.scale;
  final length = lead + span + (last - b).distance;
  return (canvas, t) {
    route.paint(canvas, Offset.zero);
    final u = trip.progress(t);
    final distance = ease(u) * length;
    final p = u >= 1
        ? b
        : distance < lead
        ? Offset.lerp(a, first, distance / lead)!
        : distance <= lead + span
        ? route.point(shaft, (distance - lead) / span)
        : Offset.lerp(
            last,
            b,
            (distance - lead - span) / (length - lead - span),
          )!;
    final radius = size * ease(trip.visibility(u));
    canvas.save();
    canvas.translate(p.dx, p.dy);
    canvas.scale(radius);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-.53, -.42, 1.06, .84),
        const Radius.circular(.17),
      ),
      Paint()..color = const Color(0xffde651d),
    );
    final ink = Paint()
      ..color = const Color(0xffffffff)
      ..strokeWidth = .085
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(-.28, -.1), const Offset(.28, -.1), ink);
    canvas.drawLine(const Offset(-.28, .1), const Offset(.1, .1), ink);
    canvas.restore();
  };
}
