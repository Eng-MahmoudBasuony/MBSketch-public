import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import '../../document/domain/raster_artwork.dart';
import 'reference_analysis_image_limits.dart';

/// Bounded analysis pixels; owns only temporary codec/image resources.
Future<Uint8List> normalizeReferenceAnalysisImage(Uint8List bytes) async {
  if (bytes.isEmpty || bytes.length > referenceAnalysisImageByteLimit) {
    throw const FormatException('Invalid reference image');
  }
  final size = rasterDimensions(bytes);
  if (size.width * size.height > referenceAnalysisImagePixelLimit) {
    throw const FormatException('Invalid reference image');
  }
  final scale = math.min(1.0, referenceAnalysisImageEdge / size.longestSide);
  final codec = await instantiateImageCodec(
    bytes,
    targetWidth: (size.width * scale).round().clamp(
      1,
      referenceAnalysisImageEdge,
    ),
    targetHeight: (size.height * scale).round().clamp(
      1,
      referenceAnalysisImageEdge,
    ),
  );
  try {
    final image = (await codec.getNextFrame()).image;
    try {
      return await _png(image);
    } finally {
      image.dispose();
    }
  } finally {
    codec.dispose();
  }
}

Future<Uint8List> _png(Image image) async {
  final data = await image.toByteData(format: ImageByteFormat.png);
  if (data == null) throw const FormatException('Invalid reference image');
  return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
}
