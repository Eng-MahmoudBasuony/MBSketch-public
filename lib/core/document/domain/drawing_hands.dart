import 'dart:ui';
import 'dart:math' as math;

const legacyHandAssets = ['Light-Skin', 'Dark-Skin', 'Cartoon', 'ScrapBook'];

/// Nib coordinates in each asset's original pixel dimensions. Existing IDs
/// retain their placement and persistence semantics.
class DrawingHand {
  const DrawingHand(
    this.asset,
    this.label,
    this.tip, {
    this.sourceSize = const Size(1536, 1024),
    this.rotation = 0,
  });
  final String asset, label;
  final Offset tip;
  final Size sourceSize;
  final double rotation;

  Offset rotate(Offset point) => Offset(
    point.dx * math.cos(rotation) - point.dy * math.sin(rotation),
    point.dx * math.sin(rotation) + point.dy * math.cos(rotation),
  );

  Rect get previewBounds {
    final corners = [
      Offset.zero,
      Offset(sourceSize.width, 0),
      Offset(0, sourceSize.height),
      Offset(sourceSize.width, sourceSize.height),
    ].map(rotate);
    final xs = corners.map((p) => p.dx), ys = corners.map((p) => p.dy);
    return Rect.fromLTRB(
      xs.reduce(math.min),
      ys.reduce(math.min),
      xs.reduce(math.max),
      ys.reduce(math.max),
    );
  }

  static const size = Size(460.8, 307.2);

  /// Keep the original default for callers with stored legacy dimensions.
  /// Rendering supplies the loaded, reference-normalized logical size.
  Rect placement(Offset point, {Size displaySize = size}) =>
      (point -
          Offset(
            tip.dx * displaySize.width / sourceSize.width,
            tip.dy * displaySize.height / sourceSize.height,
          )) &
      displaySize;
}

const additionalHands = <DrawingHand>[
  DrawingHand('fineliner-light-right-v1', 'Fine pen', Offset(231, 582)),
  DrawingHand('front-black-marker-right-v1', 'Front marker', Offset(579, 47)),
  // Match the light pencil axis: (0, 0) to (378, 589).
  // Original marker axis: (250, 111) to (872, 482). Rotate around the nib.
  DrawingHand(
    'hand-writing-marker',
    'Writing marker',
    Offset(250, 111),
    rotation: 0.4624167888104367,
  ),
  DrawingHand('marker-blue-right-v1', 'Blue marker', Offset(294, 583)),
  DrawingHand('marker-dark-right-v1', 'Dark skin marker', Offset(179, 665)),
  DrawingHand(
    'technical-pen-wheat-right-v1',
    'Technical pen',
    Offset(176, 499),
  ),
  DrawingHand('ink-pen-wheat-right-v2', 'Wheat skin ink pen', Offset(517, 32)),
  DrawingHand(
    'wheat-black-pencil-right-v1',
    'Wheat skin black pencil',
    Offset(2, 3),
    sourceSize: Size(840, 1080),
  ),
  DrawingHand(
    'wheat-black-fineliner-right-v1',
    'Wheat skin black fineliner',
    Offset(10, 6),
    sourceSize: Size(1106, 1422),
  ),
];
