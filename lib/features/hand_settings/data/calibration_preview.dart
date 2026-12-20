import 'dart:convert';
import 'dart:typed_data';

(Uint8List, double)? decodeCalibrationImage(String encoded) {
  try {
    final bytes = base64Decode(encoded);
    // PNG IHDR dimensions avoid creating a second native image for layout.
    if (bytes.length < 24) return null;
    final data = ByteData.sublistView(bytes);
    final width = data.getUint32(16), height = data.getUint32(20);
    if (width == 0 || height == 0) return null;
    return (bytes, width / height);
  } on FormatException {
    return null;
  }
}
