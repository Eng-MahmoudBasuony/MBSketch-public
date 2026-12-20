part of 'artwork.dart';

Future<Artwork> _buildSvgArtwork(String source) async {
  ui.Rect? geometryBounds, paintBounds;
  final strokeLengths = <double>[];
  final strokeClips = <ui.Path?>[];
  final settledSource = resolveWpfStraightJoins(source);
  final penSource = localTracePenSource(source);
  if (penSource != null) return _localSvg(source, penSource);
  // Explicit vector opt-in uses the original SVG's own contours and paint.
  // Ordinary imports and legacy traces keep their existing behavior.
  if (source.contains('data-mbsketch-reveal="$contourPaintReveal"') ||
      source.contains('data-mbsketch-reveal="$faithfulPaintReveal"')) {
    final marker = XmlDocument.parse(source).rootElement
        .getAttribute('data-mbsketch-reveal');
    if (marker == contourPaintReveal || marker == faithfulPaintReveal) {
      return _localSvg(source, source, vectorPaint: true);
    }
  }
  List<PenStroke> ink(List<ui.Path> paths) {
    if (!usesPenAlignedReveal(source)) return const [];
    return centerlineStrokes(
      paths.expand((p) => p.computeMetrics()).toList(),
      source.contains(strokeRouteAttribute)
          ? XmlDocument.parse(source).rootElement
                .getAttribute(strokeRouteAttribute)
          : null,
    );
  }

  final parsed = SvgContours.parse(
    source,
    settledPaintSource: settledSource,
    onStrokeLengths: strokeLengths.addAll,
    onStrokeClips: strokeClips.addAll,
    onBounds: (geometry, paint) {
      geometryBounds = geometryBounds?.expandToInclude(geometry) ?? geometry;
      paintBounds = paintBounds?.expandToInclude(paint) ?? paint;
    },
  );
  final warnings = {...parsed.$2};
  final picture = await SvgPaint(settledSource, warnings).load();
  // Traced paths share the source viewport with the original color layer.
  if (source.contains('data-mbsketch-viewport="paint"') ||
      (usesPenAlignedReveal(source) &&
          source.contains('data-mbsketch-viewport="source"')) ||
      geometryBounds == null ||
      paintBounds == null ||
      parsed.$2.isNotEmpty ||
      paintBounds!.width <= 0 ||
      paintBounds!.height <= 0) {
    return Artwork(
      picture.picture,
      picture.size,
      parsed.$1,
      warnings.toList(),
      penStrokes: ink(parsed.$1),
      strokeLengths: strokeLengths,
      strokeClips: strokeClips,
    );
  }
  // WPF DrawingImage fits the actual drawing bounds, not SVG document whitespace.
  // Keep vector artwork and path geometry; no raster crop or image resampling.
  final bounds = paintBounds!;
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder)
    ..translate(-bounds.left, -bounds.top)
    ..drawPicture(picture.picture);
  final normalized = recorder.endRecording();
  picture.picture.dispose();
  final shifted = parsed.$1.map((path) => path.shift(-bounds.topLeft)).toList();
  return Artwork(
    normalized,
    bounds.size,
    shifted,
    penStrokes: ink(shifted),
    warnings.toList(),
    strokeLengths: strokeLengths,
    strokeClips: strokeClips
        .map((clip) => clip?.shift(-bounds.topLeft))
        .toList(),
  );
}
