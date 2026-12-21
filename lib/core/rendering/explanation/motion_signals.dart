import 'dart:math' as math;
import 'dart:ui';

import 'motion_geometry.dart';

MotionDraw? rainfall(InkGeometry drops, double cycles) {
  final lines = drops.lines;
  if (lines.length < 2 ||
      lines.length > 32 ||
      lines.any(
        (p) => p.length <= 0 || drops.point(p, 1).dy <= drops.point(p, 0).dy,
      )) {
    return null;
  }
  final stroke = drops.layer.centerlineInk!;
  return (canvas, t) {
    final amount = ease(math.min(t, 1 - t) * 10);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..color = stroke.color
      ..strokeCap = StrokeCap.round
      ..strokeWidth = stroke.width;
    canvas.save();
    canvas.translate(drops.origin.dx, drops.origin.dy);
    canvas.scale(drops.scale);
    for (final (i, line) in lines.indexed) {
      final cycle = (t * cycles + i * .37) % 1;
      final head = cycle * 1.45;
      final start = (head - .45).clamp(0.0, 1.0) * amount;
      final stop = 1 - (1 - head.clamp(0.0, 1.0)) * amount;
      if (stop > start) {
        canvas.drawPath(
          line.extractPath(line.length * start, line.length * stop),
          paint,
        );
      }
    }
    canvas.restore();
  };
}

/// Repeat a continuous horizontal period at constant amplitude.
MotionDraw? frequency(InkGeometry wave, {required bool restore}) {
  final path = wave.lines.singleOrNull;
  if (path == null || path.length <= 0) return null;
  final start = wave.point(path, 0), end = wave.point(path, 1);
  final period = end.dx - start.dx;
  if (period < wave.bounds.width * .94 || (end.dy - start.dy).abs() > 2) {
    return null;
  }
  var x = start.dx, low = start.dy, high = start.dy;
  for (var i = 1; i <= 48; i++) {
    final p = wave.point(path, i / 48);
    if (p.dx < x) return null;
    x = p.dx;
    low = math.min(low, p.dy);
    high = math.max(high, p.dy);
  }
  if (high - start.dy < 2 || start.dy - low < 2) return null;
  return (canvas, t) {
    final cycles = 1 + ease(t / .62) * (restore ? ease((1 - t) / .32) : 1);
    canvas.save();
    canvas.clipRect(wave.bounds.inflate(2));
    canvas.translate(start.dx, 0);
    canvas.scale(1 / cycles, 1);
    canvas.translate(-start.dx, 0);
    wave.paint(canvas, Offset.zero);
    wave.paint(canvas, Offset(period, 0));
    canvas.restore();
  };
}
