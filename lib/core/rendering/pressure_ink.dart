part of 'contour_ink.dart';

const pressureInkKey = 'FlutterPressureInkV1';

/// The default reveal dries to the source artwork. Retained ink uses the
/// same pressure curve over the whole path, including its completed end.
extension _PressureInk on InkMotion {
  void _paintPressureInk(
    Canvas canvas,
    _Run run,
    double p,
    Color color,
    double rotation, {
    required bool retain,
    required PenInk penInk,
  }) {
    final line = run.line;
    final width = run.width;
    final length = line.length;
    final wetLength = (18 * width).clamp(.18 * length, .85 * length);
    final steps = (wetLength / (width * .35)).ceil().clamp(12, 64);
    // Smaller spacing softens the transitions between permanent round caps.
    final stride = wetLength / (retain ? steps * 3 : steps);
    final end = p * length;
    // Stay on a fixed distance grid even if preview and export use different fps.
    final first = retain ? 0 : math.max(0, (end / stride).floor() - steps);
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = penInk.style == PenStyle.marker
          ? StrokeCap.square
          : StrokeCap.round
      ..blendMode = BlendMode.src;
    Path segment(double a, double b) => run.reverse
        ? line.extractPath(length - b, length - a)
        : line.extractPath(a, b);
    final visible = segment(0, end);
    // Isolate the round joins so overlaps cannot darken translucent colors
    // or replace pixels belonging to another layer.
    canvas.saveLayer(visible.getBounds().inflate(width), Paint());
    if (first > 0) {
      canvas.drawPath(
        segment(0, first * stride),
        ink
          ..color = color
          ..strokeWidth = width,
      );
    }
    final wet = _ease((1 - p) / .12);
    for (var i = first; i * stride < end; i++) {
      final start = i * stride;
      final stop = math.min(end, start + stride);
      final mid = (start + stop) / 2;
      final pressure = _contact(run, mid / length, rotation);
      final fresh = retain
          ? (penInk.style == PenStyle.classic ? .68 : 1.0)
          : wet * _ease(1 - (end - mid) / wetLength);
      final sample = penInk.sample(pressure, fresh);
      ink
        ..strokeWidth = width * sample.width
        ..color = color.withValues(alpha: color.a * sample.density);
      canvas.drawPath(segment(start, stop), ink);
    }
    if (penInk.style == PenStyle.pencil) {
      _graphite(canvas, run, end, stride);
    }
    canvas.restore();
  }
}

/// Lift pigment from the isolated ink layer. Fixed sample positions keep
/// paper texture stable across frames, zoom levels and reversed strokes.
void _graphite(Canvas canvas, _Run run, double end, double stride) {
  final random = math.Random(31);
  final flecks = <Offset>[];
  for (var i = 0; i * stride < end; i++) {
    final distance = i * stride;
    final tangent = run.line.getTangentForOffset(
      run.reverse ? run.line.length - distance : distance,
    );
    if (tangent == null) continue;
    final along = tangent.vector;
    final across = Offset(-along.dy, along.dx);
    for (var j = 0; j < 4; j++) {
      flecks.add(
        tangent.position +
            across * ((random.nextDouble() - .5) * run.width) +
            along * ((random.nextDouble() - .5) * stride),
      );
    }
  }
  canvas.drawPoints(
    PointMode.points,
    flecks,
    Paint()
      ..blendMode = BlendMode.dstOut
      ..color = const Color(0x66000000)
      ..strokeWidth = run.width * .12
      ..strokeCap = StrokeCap.round,
  );
}
