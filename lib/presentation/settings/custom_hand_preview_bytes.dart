import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;

/// Prepare immutable encoded-image bytes outside widget builds. Each owning
/// preview keeps its result until its source changes; no process-wide cache.
Future<Uint8List?> decodeHandPreviewBytes(String encoded) =>
    compute(_decodeHandPreviewBytes, encoded);

Uint8List? _decodeHandPreviewBytes(String encoded) {
  try {
    return base64Decode(encoded);
  } on FormatException {
    return null;
  }
}
