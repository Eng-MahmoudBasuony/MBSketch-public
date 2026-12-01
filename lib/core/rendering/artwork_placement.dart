import 'dart:math' as math;
import 'dart:ui';

/// Uniform fitting geometry shared by settled rendering and entrance transforms.
class ArtworkPlacement {
  const ArtworkPlacement._(this.scale, this.paintedSize);
  final double scale;
  final Size paintedSize;
  Offset get center => Offset(paintedSize.width / 2, paintedSize.height / 2);

  factory ArtworkPlacement.fit(Size artwork, Size bounds) {
    final scale = math.min(
      bounds.width / artwork.width,
      bounds.height / artwork.height,
    );
    return ArtworkPlacement._(scale, artwork * scale);
  }
}
