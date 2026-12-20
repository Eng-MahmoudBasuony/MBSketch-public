part of 'artwork.dart';

extension _HandAssets on ArtworkStore {
  Future<ui.Image> _decodeHand(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  }

  Future<void> _loadHands() async {
    for (final (i, name) in legacyHandAssets.indexed) {
      if (_disposed) return;
      // Startup retry resumes partial hand loading without replacing live images.
      if (hands.containsKey(i)) continue;
      final data = await rootBundle.load('assets/hands/$name.png');
      final image = await _decodeHand(data.buffer.asUint8List());
      if (_disposed) {
        image.dispose();
        return;
      }
      hands[i] = image;
      handSizes[i] = pngLogicalSize(data.buffer.asUint8List(), hands[i]!);
    }
    for (final (index, hand) in additionalHands.indexed) {
      if (_disposed) return;
      if (hands.containsKey(index + 6)) continue;
      final data = await rootBundle.load('assets/hands/${hand.asset}.png');
      final image = await _decodeHand(data.buffer.asUint8List());
      if (_disposed) {
        image.dispose();
        return;
      }
      hands[index + 6] = image;
      // Match the light hand's logical height, including its PNG DPI.
      // Preserve each asset's aspect ratio; do not stretch or crop the sprite.
      final height = handSizes[0]!.height;
      handSizes[index + 6] = ui.Size(
        hands[index + 6]!.width / hands[index + 6]!.height * height,
        height,
      );
    }
  }

  Future<void> _loadCustomHand(String? encoded) async {
    if (_disposed || encoded == null || customHands.containsKey(encoded)) {
      return;
    }
    final bytes = await compute(base64Decode, encoded);
    if (_disposed) return;
    final image = await _decodeHand(bytes);
    if (_disposed) {
      image.dispose();
      return;
    }
    if (customHands.containsKey(encoded)) {
      image.dispose();
      return;
    }
    customHands[encoded] = image;
    customHandSizes[encoded] = pngLogicalSize(bytes, customHands[encoded]!);
  }
}

// WPF BitmapImage uses PNG physical resolution when determining intrinsic DIP
// size. Retain it instead of shrinking all bundled hands to a guessed width.
ui.Size pngLogicalSize(Uint8List bytes, ui.Image image) {
  double dpiX = 96, dpiY = 96;
  final data = ByteData.sublistView(bytes);
  var offset = 8;
  while (offset + 12 <= bytes.length) {
    final length = data.getUint32(offset);
    if (offset + 12 + length > bytes.length) break;
    final type = String.fromCharCodes(bytes.sublist(offset + 4, offset + 8));
    if (type == 'pHYs' && length == 9 && bytes[offset + 16] == 1) {
      final x = data.getUint32(offset + 8), y = data.getUint32(offset + 12);
      if (x > 0) dpiX = x * .0254;
      if (y > 0) dpiY = y * .0254;
      break;
    }
    offset += length + 12;
  }
  return ui.Size(image.width * 96 / dpiX, image.height * 96 / dpiY);
}
