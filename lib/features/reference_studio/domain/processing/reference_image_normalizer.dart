import 'dart:typed_data';
import 'dart:ui';

// Preserve the established reference import/generation resource limits.
const referenceImageByteLimit = 40000000;
const referenceImagePixelLimit = 16000000;

Future<Uint8List> normalizeReferenceImage(Uint8List bytes) async {
  if (bytes.length > referenceImageByteLimit) {
    throw const FormatException('Image too large');
  }
  final buffer = await ImmutableBuffer.fromUint8List(bytes);
  try {
    final descriptor = await ImageDescriptor.encoded(buffer);
    try {
      if (descriptor.width * descriptor.height > referenceImagePixelLimit) {
        throw const FormatException('Image too large');
      }
      final codec = await descriptor.instantiateCodec();
      try {
        final image = (await codec.getNextFrame()).image;
        try {
          return (await image.toByteData(format: ImageByteFormat.png))!.buffer
              .asUint8List();
        } finally {
          image.dispose();
        }
      } finally {
        codec.dispose();
      }
    } finally {
      descriptor.dispose();
    }
  } finally {
    buffer.dispose();
  }
}
