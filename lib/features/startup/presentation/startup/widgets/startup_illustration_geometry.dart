part of 'startup_illustration.dart';

/// Geometry in the approved asset's viewBox, uniformly fitted to any viewport.
/// These are artwork coordinates, never editor/document element coordinates.
abstract final class StartupIllustrationGeometry {
  static const size = Size(1672, 941);
  static const logo = Rect.fromLTRB(459, 282, 1195, 522);
  static const stroke = Rect.fromLTRB(480, 530, 1080, 602);
  static const pencil = Rect.fromLTRB(1068, 485, 1268, 614);
  static const caption = Rect.fromLTRB(670, 616, 1005, 675);
  static const pencilTip = Offset(1076, 578);
  static const duration = Duration(milliseconds: 1400);
  static const revealWidth = 24.0;
  static const minimumCaptionFontSize = 14.0;
  static const captionFontSize = 37.0;
  static const liveCaptionTop = 623.0;
  static final path = _path();
  static final metric = path.computeMetrics().single;

  static Path _path() {
    const points = <Offset>[
      Offset(487, 591),
      Offset(505, 582.5),
      Offset(523, 576),
      Offset(541, 571),
      Offset(559, 566),
      Offset(577, 561.5),
      Offset(595, 557.5),
      Offset(613, 554.5),
      Offset(631, 551.5),
      Offset(649, 549),
      Offset(667, 546.5),
      Offset(685, 544.5),
      Offset(703, 543.5),
      Offset(721, 541.5),
      Offset(739, 540.5),
      Offset(757, 540),
      Offset(775, 540),
      Offset(793, 540),
      Offset(811, 540),
      Offset(829, 540.5),
      Offset(847, 541),
      Offset(865, 542),
      Offset(883, 543),
      Offset(901, 544.5),
      Offset(919, 546),
      Offset(937, 547.5),
      Offset(955, 550),
      Offset(973, 552.5),
      Offset(991, 555.5),
      Offset(1009, 558.5),
      Offset(1027, 561.5),
      Offset(1045, 565.5),
      Offset(1063, 569.5),
      pencilTip,
    ];
    final result = Path()..moveTo(points.first.dx, points.first.dy);
    // Interpolate the sampled centerline; no sharp polyline rotations.
    for (var i = 0; i < points.length - 1; i++) {
      final before = points[math.max(0, i - 1)];
      final start = points[i], end = points[i + 1];
      final after = points[math.min(points.length - 1, i + 2)];
      final a = start + (end - before) / 6;
      final b = end - (after - start) / 6;
      result.cubicTo(a.dx, a.dy, b.dx, b.dy, end.dx, end.dy);
    }
    return result;
  }

  // Analytic easing avoids cubic-solver plateaus at very slow loading speeds.
  static double progress(double value) =>
      .5 - .5 * math.cos(math.pi * value.clamp(0.0, 1.0));

  static ui.Tangent tangent(double progress) =>
      metric.getTangentForOffset(metric.length * progress.clamp(0.0, 1.0))!;
}
