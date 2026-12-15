import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/artwork.dart';

/// Prepares the image draft using the existing shared artwork dimensions.
/// The store is borrowed; cached artwork ownership stays with that store.
Future<Graphic> prepareImageEdit(Graphic draft, ArtworkStore artworks) async {
  final artwork = await artworks.load(draft);
  return draft.copyWith(
    height: draft.width * artwork.size.height / artwork.size.width,
  );
}
