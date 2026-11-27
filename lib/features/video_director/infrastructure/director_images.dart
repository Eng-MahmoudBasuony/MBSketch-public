import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import '../../../domain/raster_artwork.dart';
import '../domain/director_reference.dart';

/// Owns only temporary codec/picture/image resources, never cached artwork.
class DirectorImages {
  const DirectorImages();

  Future<DirectorReference> normalize(
    DirectorImageRole role,
    String name,
    Uint8List bytes,
  ) async {
    if (bytes.isEmpty || bytes.length > directorImageByteLimit) {
      throw const FormatException('Invalid reference image');
    }
    final size = rasterDimensions(bytes);
    if (size.width * size.height > directorImagePixelLimit) {
      throw const FormatException('Invalid reference image');
    }
    final scale = math.min(1.0, directorAnalysisEdge / size.longestSide);
    final codec = await instantiateImageCodec(
      bytes,
      targetWidth: (size.width * scale).round().clamp(1, directorAnalysisEdge),
      targetHeight: (size.height * scale).round().clamp(
        1,
        directorAnalysisEdge,
      ),
    );
    try {
      final image = (await codec.getNextFrame()).image;
      try {
        return DirectorReference(role, name, await _png(image));
      } finally {
        image.dispose();
      }
    } finally {
      codec.dispose();
    }
  }

  /// Fixed analysis panels carry explicit roles in the prompt. These coordinates
  /// belong to a temporary contact sheet, never to document elements or export.
  Future<Uint8List?> context({
    Uint8List? frame,
    List<DirectorReference> references = const [],
  }) async {
    final panels = [?frame, for (final r in references) r.png];
    if (panels.isEmpty) return null;
    if (panels.length == 1) return panels.single;
    final images = <Image>[];
    final recorder = PictureRecorder();
    try {
      for (final bytes in panels) {
        final codec = await instantiateImageCodec(bytes);
        try {
          images.add((await codec.getNextFrame()).image);
        } finally {
          codec.dispose();
        }
      }
      const edge = directorAnalysisEdge;
      final canvas = Canvas(recorder);
      canvas.drawColor(const Color(0xffeeeeee), BlendMode.src);
      final height = edge ~/ panels.length;
      for (final (index, image) in images.indexed) {
        final scale = math.min(edge / image.width, height / image.height);
        final width = image.width * scale, h = image.height * scale;
        canvas.drawImageRect(
          image,
          Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
          Rect.fromLTWH(
            (edge - width) / 2,
            index * height + (height - h) / 2,
            width,
            h,
          ),
          Paint()..filterQuality = FilterQuality.medium,
        );
      }
      final picture = recorder.endRecording();
      try {
        final image = await picture.toImage(edge, edge);
        try {
          return await _png(image);
        } finally {
          image.dispose();
        }
      } finally {
        picture.dispose();
      }
    } finally {
      if (recorder.isRecording) recorder.endRecording().dispose();
      for (final image in images) {
        image.dispose();
      }
    }
  }

  Future<Uint8List> _png(Image image) async {
    final data = await image.toByteData(format: ImageByteFormat.png);
    if (data == null) throw const FormatException('Invalid reference image');
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }
}
