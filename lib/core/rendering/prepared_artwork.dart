part of 'artwork.dart';

class Artwork {
  Artwork(
    this.picture,
    this.size,
    List<ui.Path> paths,
    this.warnings, {
    this.isRaster = false,
    this.revealPaint = false,
    this.contourReveal,
    this.writing,
    this.letterHeight,
    this.sourcePixelPaint = false,
    this.penStrokes = const [],
    this.preview,
    List<double>? strokeLengths,
    List<ui.Path?>? strokeClips,
    List<int>? strokeColors,
  }) : strokeClips = List.unmodifiable(strokeClips ?? const <ui.Path?>[]),
       strokeColors = List.unmodifiable(strokeColors ?? const <int>[]),
       _strokeLengths = strokeLengths == null
           ? null
           : List.unmodifiable(strokeLengths),
       paths = List.unmodifiable(paths),
       metrics = List.unmodifiable(
         paths.expand((p) => p.computeMetrics()).toList(),
       );
  final bool isRaster;
  final bool revealPaint;
  final PaintReveal? contourReveal;
  final InkMotion? writing;

  /// Typical visible glyph height, excluding detached diacritics.
  final double? letterHeight;
  final bool sourcePixelPaint;
  final List<PenStroke> penStrokes;
  // Sample once when needed, rather than scanning every contour every frame.
  late final List<ui.Offset> paintRevealGuide = () {
    final points = <ui.Offset>[];
    for (final metric in metrics) {
      for (var i = 0; i <= 24; i++) {
        final tangent = metric.getTangentForOffset(metric.length * i / 24);
        if (tangent != null) points.add(tangent.position);
      }
    }
    return List.generate(128, (i) {
      final x = size.width * i / 127;
      var y = size.height / 2, closest = double.infinity;
      for (final point in points) {
        final distance = (point.dx - x).abs();
        if (distance < closest) {
          closest = distance;
          y = point.dy;
        }
      }
      return ui.Offset(x, y);
    });
  }();

  ui.Offset paintRevealPoint(double progress) {
    final index = progress.clamp(0.0, 1.0) * 127;
    final start = index.floor(), end = index.ceil();
    return ui.Offset.lerp(
      paintRevealGuide[start],
      paintRevealGuide[end],
      index - start,
    )!;
  }

  final ui.Image? preview;
  void paint(ui.Canvas canvas, {bool usePreviewCache = true}) {
    final cached = preview;
    if ((usePreviewCache || sourcePixelPaint) && cached != null) {
      canvas.drawImageRect(
        cached,
        ui.Offset.zero &
            ui.Size(cached.width.toDouble(), cached.height.toDouble()),
        ui.Offset.zero & size,
        ui.Paint()..filterQuality = ui.FilterQuality.low,
      );
    } else {
      canvas.drawPicture(picture);
    }
  }

  final List<ui.Path?> strokeClips;

  /// Per-contour ink for explicitly coloured text. Empty retains legacy pen ink.
  final List<int> strokeColors;
  final List<double>? _strokeLengths;
  late final List<double> strokeLengths =
      _strokeLengths?.length == metrics.length
      ? _strokeLengths!
      : List.unmodifiable(metrics.map((m) => m.length));
  late final double strokeLength = strokeLengths.fold(
    0,
    (sum, value) => sum + value,
  );
  final ui.Picture picture;
  final ui.Size size;
  final List<ui.Path> paths;
  final List<ui.PathMetric> metrics;
  final List<String> warnings;
  late final double length = metrics.fold(0, (n, p) => n + p.length);
  RetainedInkCache? _retained;
  RetainedInkCache get retainedInk => _retained ??= RetainedInkCache();

  void dispose() {
    _retained?.dispose();
    preview?.dispose();
    picture.dispose();
  }
}
