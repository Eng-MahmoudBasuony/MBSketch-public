import 'dart:math' as math;
import 'dart:ui';

import '../document/domain/project.dart';
import 'graphic_transform.dart';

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

/// Geometry used both for layer painting and for placing editable child paths.
({double scale, Size size, Offset offset}) placedArtwork(
  Graphic g,
  Size natural,
) {
  final fit = ArtworkPlacement.fit(natural, g.rect.size);
  final centered = g.sourceJson['FlutterContentAlignment'] == 'center';
  final scale = centered && g.text != null
      ? fit.scale.clamp(0.0, 1.0)
      : fit.scale;
  final size = natural * scale;
  final offset = centered
      ? Offset((g.width - size.width) / 2, (g.height - size.height) / 2)
      : Offset.zero;
  return (scale: scale, size: size, offset: offset);
}

Offset placedTip(Graphic g, Offset tip, Offset alignment, double scale) =>
    rotatePoint(
      g.rect.topLeft + alignment + tip * scale,
      g.rect.center,
      g.rotation,
    );
