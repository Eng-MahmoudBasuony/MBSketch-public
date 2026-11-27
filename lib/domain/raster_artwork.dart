import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'project.dart';

/// Self-contained image data. It is additive metadata; legacy vectors and text
/// do not enter this rendering path. Crops retain pixels, not vector traces.
const rasterArtworkKey = 'FlutterRasterArtwork';
Map<String, dynamic>? rasterArtwork(Graphic graphic) {
  final value = graphic.sourceJson[rasterArtworkKey];
  return value is Map ? Map<String, dynamic>.from(value) : null;
}

Uint8List rasterBytes(Map<String, dynamic> data) {
  final encoded = data['bytes'] ?? data['png'];
  if (encoded is! String || encoded.length > 54000000) {
    throw const FormatException('Invalid image data');
  }
  final bytes = base64Decode(encoded);
  final size = rasterDimensions(bytes);
  if (size.width <= 0 ||
      size.height <= 0 ||
      size.width * size.height > 16000000) {
    throw const FormatException('Image dimensions too large');
  }
  return bytes;
}

Rect rasterCrop(Map<String, dynamic> data) {
  final values = data['crop'];
  if (values == null) return const Rect.fromLTWH(0, 0, 1, 1);
  if (values is! List ||
      values.length != 4 ||
      values.any((n) => n is! num || !n.isFinite)) {
    throw const FormatException('Invalid image crop');
  }
  final r = Rect.fromLTWH(
    (values[0] as num).toDouble(),
    (values[1] as num).toDouble(),
    (values[2] as num).toDouble(),
    (values[3] as num).toDouble(),
  );
  if (r.left < 0 ||
      r.top < 0 ||
      r.width <= 0 ||
      r.height <= 0 ||
      r.right > 1.0000001 ||
      r.bottom > 1.0000001) {
    throw const FormatException('Invalid image crop');
  }
  return r;
}

/// Inspect dimensions before allocating a decoded image. Original bytes remain intact.
Size rasterDimensions(Uint8List bytes) {
  final b = ByteData.sublistView(bytes);
  if (bytes.length >= 24 &&
      bytes[0] == 137 &&
      bytes[1] == 80 &&
      bytes[2] == 78 &&
      bytes[3] == 71) {
    return Size(b.getUint32(16).toDouble(), b.getUint32(20).toDouble());
  }
  if (bytes.length >= 4 && bytes[0] == 255 && bytes[1] == 216) {
    var offset = 2;
    while (offset + 3 < bytes.length) {
      if (bytes[offset++] != 255) throw const FormatException('Invalid JPEG');
      while (offset < bytes.length && bytes[offset] == 255) {
        offset++;
      }
      if (offset >= bytes.length) break;
      final marker = bytes[offset++];
      if (marker == 217 || marker == 218) break;
      if (marker == 1 || (marker >= 208 && marker <= 215)) continue;
      if (offset + 2 > bytes.length) break;
      final length = b.getUint16(offset);
      if (length < 2 || offset + length > bytes.length) break;
      if ({
            192,
            193,
            194,
            195,
            197,
            198,
            199,
            201,
            202,
            203,
            205,
            206,
            207,
          }.contains(marker) &&
          length >= 8) {
        return Size(
          b.getUint16(offset + 5).toDouble(),
          b.getUint16(offset + 3).toDouble(),
        );
      }
      offset += length;
    }
  }
  throw const FormatException('Expected a valid PNG or JPEG image');
}
