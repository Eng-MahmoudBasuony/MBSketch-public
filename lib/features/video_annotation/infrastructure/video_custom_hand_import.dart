import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

/// Validate the PNG before persisting its existing base64 representation.
/// Decoding resources are temporary; the playback store owns the final image.
Future<String> prepareVideoCustomHand(Uint8List bytes) async {
  const pngSignature = <int>[137, 80, 78, 71, 13, 10, 26, 10];
  if (bytes.length < pngSignature.length ||
      !listEquals(bytes.sublist(0, pngSignature.length), pngSignature)) {
    throw const FormatException('A valid PNG drawing hand is required.');
  }
  final codec = await ui.instantiateImageCodec(bytes);
  try {
    final frame = await codec.getNextFrame();
    frame.image.dispose();
  } finally {
    codec.dispose();
  }
  return compute(base64Encode, bytes);
}
