import 'dart:ui';

import 'artwork.dart';
import 'color_sweep.dart';
import 'object_color.dart';

/// Three disjoint regions preserve alpha even on transparent artwork.
/// The wet edge carries soft pigment, followed by detail and full contrast.
Offset paintColorSweep(
  Canvas canvas,
  Artwork art,
  double progress,
  double seconds,
  ObjectColor? objects,
) {
  final sweep = objects ?? ColorSweep(art.size, seconds);
  final front = sweep.at(progress);
  // Between spoken cues the completed color is static. Repaint it once
  // without a wet edge or an additional blur layer.
  if (objects?.schedule?.ends.containsValue(progress) == true) {
    canvas.save();
    canvas.clipPath(front.mask, doAntiAlias: false);
    art.paint(canvas, usePreviewCache: false);
    canvas.restore();
    return front.tip;
  }
  // Compress the trail towards both endpoints so the final pixel settles
  // continuously, without an end-of-layer switch to a different image.
  final lag =
      objects?.schedule?.lag(progress) ??
      progress * (1 - progress) * (objects == null ? .35 : .11);
  final detail = sweep.at(progress - lag).mask;
  final dry = sweep.at(progress - 2 * lag).mask;
  final bounds = Offset.zero & art.size;
  final sigma = art.size.shortestSide / 90;

  void band(Path region, Path? exclude, Paint? effect) {
    canvas.save();
    final mask = exclude == null
        ? region
        : (Path()
            ..fillType = PathFillType.evenOdd
            ..addPath(region, Offset.zero)
            ..addPath(exclude, Offset.zero));
    canvas.clipPath(mask, doAntiAlias: false);
    if (effect != null) canvas.saveLayer(bounds, effect);
    art.paint(canvas, usePreviewCache: false);
    if (effect != null) canvas.restore();
    canvas.restore();
  }

  // Heavier contact lays down more pigment before the original settles.
  final pressure = front.pressure;
  final gain = pressure == null ? .78 : .62 + .34 * pressure;
  final lift = pressure == null ? 36.0 : 58 * (1 - pressure);
  final wash = ColorFilter.matrix([
    gain,
    0,
    0,
    0,
    lift,
    0,
    gain,
    0,
    0,
    lift,
    0,
    0,
    gain,
    0,
    lift,
    0,
    0,
    0,
    1,
    0,
  ]);
  band(
    front.mask,
    detail,
    Paint()
      ..colorFilter = wash
      ..imageFilter = ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
  );
  band(detail, dry, Paint()..colorFilter = wash);
  band(dry, null, null);
  return front.tip;
}
