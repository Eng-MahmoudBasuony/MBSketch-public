part of 'artwork.dart';

Future<Artwork> _localSvg(
  String source,
  String penSource, {
  bool vectorPaint = false,
}) async {
  final contour = source.contains('data-mbsketch-reveal="$contourPaintReveal"');
  final faithful =
      contour || source.contains('data-mbsketch-reveal="$faithfulPaintReveal"');
  final pixelPaint =
      faithful &&
      source.contains('data-mbsketch-color-trace="pixel-boundary-v1"');
  final lengths = <double>[], clips = <ui.Path?>[];
  final parsed = SvgContours.parse(
    penSource,
    resolveSettledBounds: false,
    paintedOnly: vectorPaint,
    onStrokeLengths: lengths.addAll,
    onStrokeClips: clips.addAll,
  );
  final warnings = {...parsed.$2};
  final picture = await SvgPaint(source, warnings).load();
  // The generated SVG has the approved crop's explicit pixel viewport.
  // Pixel-boundary traces encode source pixels as adjacent rectangles.
  // Paint their native grid before scaling in preview AND export; independently
  // antialiasing tiny rectangles at fractional scales fades dark lettering.
  // The SVG remains vector data and no source resolution is discarded.
  final scale = vectorPaint
      ? 480 / math.max(picture.size.width, picture.size.height)
      : pixelPaint || contour
      ? 1.0
      : math.min(1.0, 2048 / math.max(picture.size.width, picture.size.height));
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder)
    ..scale(scale)
    ..drawPicture(picture.picture);
  final temporary = recorder.endRecording();
  ui.Image? preview;
  try {
    preview = await temporary.toImage(
      math.max(1, (picture.size.width * scale).ceil()),
      math.max(1, (picture.size.height * scale).ceil()),
    );
    PaintReveal? reveal;
    if (contour) {
      final raw = (await preview.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      final data = await compute(buildPaintReveal, {
        ...PaintReveal.samples(
          vectorPaint
              ? parsed.$1
                    .map(
                      (path) => path.transform(
                        Matrix4.diagonal3Values(scale, scale, 1).storage,
                      ),
                    )
                    .toList()
              : parsed.$1,
          vectorPaint ? picture.size * scale : picture.size,
          writing: localTraceWriting(penSource),
        ),
        if (vectorPaint) 'allPaintIsInk': true,
        'pixels': raw.buffer.asUint8List(),
        'width': preview.width,
        'height': preview.height,
      });
      reveal = PaintReveal.fromData(data);
      if (vectorPaint) {
        final matrix = Matrix4.diagonal3Values(1 / scale, 1 / scale, 1).storage;
        reveal = PaintReveal(
          reveal.masks.map((path) => path.transform(matrix)).toList(),
          reveal.points.map((point) => point / scale).toList(),
          reveal.surface.transform(matrix),
          reveal.hasInk,
        );
      }
    }
    if (vectorPaint) {
      preview.dispose();
      preview = null;
    }
    return Artwork(
      picture.picture,
      picture.size,
      parsed.$1,
      warnings.toList(),
      strokeLengths: lengths,
      strokeClips: clips,
      preview: vectorPaint ? null : preview,
      revealPaint: faithful,
      contourReveal: reveal,
      sourcePixelPaint: pixelPaint,
    );
  } catch (_) {
    preview?.dispose();
    picture.picture.dispose();
    rethrow;
  } finally {
    temporary.dispose();
  }
}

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
  if (geometryBounds == null ||
      paintBounds == null ||
      parsed.$2.isNotEmpty ||
      paintBounds!.width <= 0 ||
      paintBounds!.height <= 0) {
    return Artwork(
      picture.picture,
      picture.size,
      parsed.$1,
      warnings.toList(),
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
  return Artwork(
    normalized,
    bounds.size,
    parsed.$1.map((path) => path.shift(-bounds.topLeft)).toList(),
    warnings.toList(),
    strokeLengths: strokeLengths,
    strokeClips: strokeClips
        .map((clip) => clip?.shift(-bounds.topLeft))
        .toList(),
  );
}
