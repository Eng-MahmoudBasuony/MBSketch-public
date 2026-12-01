import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';
import 'dart:math' as math;

import '../../../core/document/domain/image_element.dart';
import '../../../core/document/domain/project.dart';
import '../../../core/document/domain/raster_artwork.dart';
import '../../../core/rendering/artwork.dart';

class ImageImport {
  const ImageImport(this.artworks);
  final ArtworkStore artworks;
  Future<Graphic> create(String name, Uint8List bytes, Size board) async {
    final data = <String, dynamic>{'bytes': base64Encode(bytes)};
    rasterBytes(data);
    final graphic = Graphic(
      name: name,
      duration: 5,
      sourceJson: freezeSource({
        rasterArtworkKey: data,
        imageElementKey: const ImageElement().toJson(),
      }),
    );
    // Decode once through the shared cache, preserving original encoded bytes.
    final artwork = await artworks.load(graphic);
    final scale = math.min(
      1.0,
      math.min(
        board.width * .7 / artwork.size.width,
        board.height * .7 / artwork.size.height,
      ),
    );
    final size = artwork.size * scale;
    return graphic.copyWith(
      width: size.width,
      height: size.height,
      x: (board.width - size.width) / 2,
      y: (board.height - size.height) / 2,
    );
  }
}
