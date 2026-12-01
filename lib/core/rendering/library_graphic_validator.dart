import '../document/domain/project.dart';
import 'artwork.dart';

class LibraryGraphicValidator {
  const LibraryGraphicValidator(this.artworks);

  final ArtworkStore artworks;

  Future<bool> isValid(Graphic graphic) async {
    if (graphic.svg == null && graphic.text == null) return false;
    try {
      final artwork = await artworks.load(graphic);
      return artwork.size.width.isFinite &&
          artwork.size.height.isFinite &&
          artwork.size.width > 0 &&
          artwork.size.height > 0;
    } catch (_) {
      return false;
    }
  }
}
