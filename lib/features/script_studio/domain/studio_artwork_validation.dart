import '../../../core/rendering/artwork.dart';

/// This notice preserves the SVG viewport instead of cropping uncertain stroke
/// bounds. It does not mean paths were dropped or failed to render. In
/// particular, valid horizontal/vertical pen strokes produce this notice.
const _retainedPathViewport =
    'Stroked path bounds require cap/join validation; viewport bounds retained.';

/// Used consistently for generation, revision and approval. All other warnings
/// remain blocking, including unknown future renderer warnings.
void validateStudioArtwork(Artwork artwork) {
  if (artwork.metrics.isEmpty) {
    throw const FormatException('Drawing has no drawable strokes');
  }
  if (artwork.warnings.any((warning) => warning != _retainedPathViewport)) {
    throw const FormatException('Drawing has unsupported SVG features');
  }
}
