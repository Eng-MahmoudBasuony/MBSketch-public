import 'studio_document.dart';
import 'studio_starter_art.dart';

class StudioAssetCatalog {
  const StudioAssetCatalog(this.library);
  final List<StudioAsset> library;

  Iterable<StudioAsset> get _starters => studioStarterArt.where(
    (a) => !library.any(
      (saved) =>
          saved.element.concept == a.element.concept && saved.style == a.style,
    ),
  );
  List<StudioAsset> get availableAssets => [...library, ..._starters];

  /// Prefer drawings already in this draft. Cross-profile reuse is unsafe
  /// even when the element describes the same concept.
  StudioAsset? reusableDrawing(StudioDocument document, StudioElement element) {
    for (final source in [document.assets.values, availableAssets]) {
      for (final asset in source) {
        if (asset.element.concept == element.concept &&
            asset.artworkKey == document.drawingArtworkKey) {
          return asset;
        }
      }
    }
    return null;
  }

  /// Rank the closest style-compatible matches first, keeping all choices.
  List<StudioAsset> assetChoicesFor(StudioElement element, String style) {
    final all = availableAssets.where((asset) => asset.style == style).toList();
    final ranked = searchAssets(all, element.query, limit: 12, style: style);
    return [...ranked, ...all.where((asset) => !ranked.contains(asset))];
  }

  List<StudioAsset> planningAssets(
    String query,
    String style, {
    String? artworkKey,
  }) => [
    ...searchAssets(library, query, limit: 8, style: style),
    ..._starters.where((a) => a.style == style),
  ].where((a) => a.artworkKey == (artworkKey ?? style)).toList();
}
