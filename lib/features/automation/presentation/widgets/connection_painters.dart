part of '../connection_art.dart';

class _NetworkBackdrop extends CustomPainter {
  const _NetworkBackdrop(this.colors, this.running);
  final ColorScheme colors;
  final bool running;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = colors.surfaceContainerLowest);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          radius: .8,
          colors: [
            colors.mint.withValues(alpha: running ? .18 : .09),
            colors.mint.withValues(alpha: 0),
          ],
        ).createShader(rect),
    );
    final dots = Paint()..color = colors.onSurface.withValues(alpha: .105);
    for (double x = 9; x < size.width; x += 16) {
      for (double y = 9; y < size.height; y += 16) {
        canvas.drawCircle(Offset(x, y), .85, dots);
      }
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(.5), const Radius.circular(20)),
      Paint()
        ..style = PaintingStyle.stroke
        ..color = colors.line,
    );
  }

  @override
  bool shouldRepaint(_NetworkBackdrop old) =>
      colors != old.colors || running != old.running;
}

class _Cable extends CustomPainter {
  const _Cable(this.color, this.running);
  final Color color;
  final bool running;
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(35, 42)
      ..cubicTo(123, 42, 70, 89, 122, 89)
      ..cubicTo(174, 89, 121, 136, 209, 136);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2;
    if (running) {
      canvas.drawPath(path, paint);
    } else {
      final metric = path.computeMetrics().first;
      for (double d = 0; d < metric.length; d += 8) {
        canvas.drawPath(metric.extractPath(d, d + 3), paint);
      }
    }
    for (final p in [const Offset(175, 42), const Offset(66, 135)]) {
      canvas.drawLine(p.translate(-4, 0), p.translate(4, 0), paint);
      canvas.drawLine(p.translate(0, -4), p.translate(0, 4), paint);
    }
  }

  @override
  bool shouldRepaint(_Cable old) =>
      color != old.color || running != old.running;
}
