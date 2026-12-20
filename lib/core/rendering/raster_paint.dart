part of 'artwork.dart';

extension _RasterPaint on ArtworkStore {
  Future<Artwork> _raster(Graphic graphic) async {
    final data = rasterArtwork(graphic)!;
    final crop = rasterCrop(data);
    final image = await _rasterImages.putIfAbsent(
      (data['bytes'] ?? data['png']) as String,
      () async {
        final bytes = rasterBytes(data);
        if (rasterDecoder != null) return rasterDecoder!(bytes);
        final codec = await ui.instantiateImageCodec(bytes);
        try {
          return (await codec.getNextFrame()).image;
        } finally {
          codec.dispose();
        }
      },
    );
    final source = ui.Rect.fromLTWH(
      crop.left * image.width,
      crop.top * image.height,
      crop.width * image.width,
      crop.height * image.height,
    );
    final style = ImageElement.of(graphic);
    final padding = style?.padding ?? 0;
    final size = ui.Size(
      source.width + padding * 2,
      source.height + padding * 2,
    );
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final outer = ui.RRect.fromRectAndRadius(
      ui.Offset.zero & size,
      ui.Radius.circular(style?.radius ?? 0),
    );
    if (style?.backgroundColor case final color?) {
      canvas.drawRRect(outer, ui.Paint()..color = ui.Color(color));
    }
    canvas.save();
    canvas.clipRRect(outer);
    canvas.drawImageRect(
      image,
      source,
      ui.Rect.fromLTWH(padding, padding, source.width, source.height),
      ui.Paint()..filterQuality = ui.FilterQuality.high,
    );
    canvas.restore();
    if (style != null && style.borderWidth > 0) {
      final borderWidth = math.min(
        style.borderWidth,
        math.min(size.width, size.height),
      );
      canvas.drawRRect(
        outer.deflate(borderWidth / 2),
        ui.Paint()
          ..color = ui.Color(style.borderColor)
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = borderWidth,
      );
    }
    final result = Artwork(
      recorder.endRecording(),
      size,
      [],
      [],
      isRaster: true,
    );
    return result;
  }
}
