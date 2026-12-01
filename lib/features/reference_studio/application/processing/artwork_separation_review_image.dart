import '../../../../core/document/domain/raster_artwork.dart';

import 'dart:typed_data';
import 'dart:ui';
import 'dart:math' as math;

/// A bounded review sheet shows actual owned pixels rather than asking vision
/// to infer a final cutout from overlapping rectangular placement metadata.
/// Tile zero is the untouched source; remaining tiles follow the supplied IDs.
Future<Uint8List> artworkSeparationReviewImage(List<Uint8List> tiles) async {
  const tileSize = 512, inset = 12, captionHeight = 30;
  const maxTiles = 33;
  if (tiles.length < 3 || tiles.length > maxTiles) {
    throw const FormatException('Invalid separation review images');
  }
  final sourceSize = rasterDimensions(tiles.first);
  final commonScale = math.min(
    1.0,
    math.min(
      (tileSize - inset * 2) / sourceSize.width,
      (tileSize - captionHeight - inset * 2) / sourceSize.height,
    ),
  );
  final columns = math.sqrt(tiles.length).ceil();
  final rows = (tiles.length / columns).ceil();
  final recorder = PictureRecorder();
  // Keep one recorder owner for the composed review image.
  final target = Canvas(recorder);
  target.drawPaint(Paint()..color = const Color(0xffffffff));
  try {
    for (var index = 0; index < tiles.length; index++) {
      final dimensions = rasterDimensions(tiles[index]);
      final decodeScale = math.min(
        1.0,
        math.min(
          (tileSize - inset * 2) / dimensions.width,
          (tileSize - captionHeight - inset * 2) / dimensions.height,
        ),
      );
      final codec = await instantiateImageCodec(
        tiles[index],
        targetWidth: math.max(1, (dimensions.width * decodeScale).round()),
        targetHeight: math.max(1, (dimensions.height * decodeScale).round()),
        allowUpscaling: false,
      );
      try {
        final image = (await codec.getNextFrame()).image;
        try {
          final left = (index % columns) * tileSize.toDouble(),
              top = (index ~/ columns) * tileSize.toDouble();
          final available = const Size(
            tileSize - inset * 2.0,
            tileSize - captionHeight - inset * 2.0,
          );
          // Compare all parts at the source's physical scale. Enlarging a tiny
          // arrow fivefold while shrinking its parent invents apparent border
          // fragments from ordinary one-pixel antialiasing at the attachment.
          final drawWidth = dimensions.width * commonScale;
          final drawHeight = dimensions.height * commonScale;
          target.drawImageRect(
            image,
            Rect.fromLTWH(
              0,
              0,
              image.width.toDouble(),
              image.height.toDouble(),
            ),
            Rect.fromLTWH(
              left + inset + (available.width - drawWidth) / 2,
              top + captionHeight + inset + (available.height - drawHeight) / 2,
              drawWidth,
              drawHeight,
            ),
            Paint(),
          );
          final paragraph =
              (ParagraphBuilder(ParagraphStyle(fontSize: 20))
                    ..pushStyle(TextStyle(color: const Color(0xff000000)))
                    ..addText(index.toString()))
                  .build();
          try {
            paragraph.layout(const ParagraphConstraints(width: tileSize * 1.0));
            target.drawParagraph(paragraph, Offset(left + inset, top));
          } finally {
            paragraph.dispose();
          }
        } finally {
          image.dispose();
        }
      } finally {
        codec.dispose();
      }
    }
    final picture = recorder.endRecording();
    try {
      final image = await picture.toImage(columns * tileSize, rows * tileSize);
      try {
        final data = (await image.toByteData(format: ImageByteFormat.png))!;
        return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
    }
  } finally {
    if (recorder.isRecording) recorder.endRecording().dispose();
  }
}
