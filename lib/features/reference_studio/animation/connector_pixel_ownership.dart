import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/foundation.dart' show compute;

import '../artwork_completion_pixels.dart';

// Learn the connector's ink from the area outside physical-subject crops. A
// majority and visible seed support are required; ambiguous mixtures fall back
// to the existing conservative proposal and visual review, never erasure.
const connectorSeedMajority = .55;
const connectorMinimumSeedPixels = 8;
const connectorInkContrast = 24;
const connectorHueBins = 12;
const connectorHueTolerance = 30.0;
const connectorCropPadding = 2;

/// Zero denotes the intact original subject; positive labels denote arrows.
/// Every original pixel has exactly one owner. No colour or hidden stroke is
/// invented. Monochrome junctions still require an actual isolated-pixel review.
Int16List? assignConnectorPixels(
  ({
    Uint8List pixels,
    int width,
    int height,
    List<Rect> connectors,
    List<Rect> subjects,
  })
  input,
) {
  final (:pixels, :width, :height, :connectors, :subjects) = input;
  if (width <= 0 ||
      height <= 0 ||
      pixels.length != width * height * 4 ||
      connectors.isEmpty ||
      connectors.length > 31 ||
      subjects.isEmpty) {
    return null;
  }
  final owners = Int16List(width * height);
  double hue(int n) {
    final i = n * 4,
        r = pixels[i].toDouble(),
        g = pixels[i + 1].toDouble(),
        b = pixels[i + 2].toDouble();
    final hi = math.max(r, math.max(g, b)),
        lo = math.min(r, math.min(g, b)),
        delta = hi - lo;
    if (delta < 8) return -1;
    final h = hi == r
        ? ((g - b) / delta) % 6
        : hi == g
        ? (b - r) / delta + 2
        : (r - g) / delta + 4;
    return (h * 60) % 360;
  }

  int contrast(int n) {
    final i = n * 4;
    return 255 - math.min(pixels[i], math.min(pixels[i + 1], pixels[i + 2]));
  }

  bool inside(Rect r, int n) =>
      r.contains(Offset((n % width + .5) / width, (n ~/ width + .5) / height));
  for (var label = 0; label < connectors.length; label++) {
    final crop = connectors[label];
    if (![
          crop.left,
          crop.top,
          crop.right,
          crop.bottom,
        ].every((v) => v.isFinite && v >= 0 && v <= 1) ||
        crop.isEmpty) {
      return null;
    }
    final left = math.max(
          0,
          (crop.left * width).floor() - connectorCropPadding,
        ),
        top = math.max(0, (crop.top * height).floor() - connectorCropPadding),
        right = math.min(
          width,
          (crop.right * width).ceil() + connectorCropPadding,
        ),
        bottom = math.min(
          height,
          (crop.bottom * height).ceil() + connectorCropPadding,
        );
    final seeds = <int>[], counts = List<int>.filled(connectorHueBins + 1, 0);
    int bin(double h) => h < 0
        ? connectorHueBins
        : (h / (360 / connectorHueBins)).round() % connectorHueBins;
    for (var y = top; y < bottom; y++) {
      for (var x = left; x < right; x++) {
        final n = y * width + x;
        if (pixels[n * 4 + 3] < connectorInkContrast ||
            contrast(n) < connectorInkContrast ||
            subjects.any((r) => inside(r, n))) {
          continue;
        }
        seeds.add(n);
        counts[bin(hue(n))]++;
      }
    }
    if (seeds.length < connectorMinimumSeedPixels) return null;
    var winner = 0;
    for (var i = 1; i < counts.length; i++) {
      if (counts[i] > counts[winner]) winner = i;
    }
    if (counts[winner] < connectorMinimumSeedPixels ||
        counts[winner] < seeds.length * connectorSeedMajority) {
      return null;
    }
    final selected = seeds.where((n) => bin(hue(n)) == winner).toList();
    var sx = 0.0, sy = 0.0;
    if (winner != connectorHueBins) {
      for (final n in selected) {
        final h = hue(n) * math.pi / 180;
        sx += math.cos(h);
        sy += math.sin(h);
      }
    }
    final target = (math.atan2(sy, sx) * 180 / math.pi + 360) % 360;
    bool matches(int n) {
      if (pixels[n * 4 + 3] == 0 || contrast(n) < 4) return false;
      final h = hue(n);
      if (winner == connectorHueBins) return h < 0 && contrast(n) >= 8;
      if (h < 0) return false;
      final difference = (h - target).abs();
      return math.min(difference, 360 - difference) <= connectorHueTolerance;
    }

    final visited = Uint8List(width * height), queue = <int>[];
    for (final n in selected) {
      visited[n] = 1;
      queue.add(n);
    }
    for (var head = 0; head < queue.length; head++) {
      final n = queue[head], x = n % width, y = n ~/ width;
      if (owners[n] != 0 && owners[n] != label + 1) return null;
      // A neutral stroke touching neutral subject ink has no colour boundary
      // proving ownership. Keep the intact original rather than cutting it.
      if (winner == connectorHueBins && subjects.any((r) => inside(r, n))) {
        return null;
      }
      owners[n] = label + 1;
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          final xx = x + dx, yy = y + dy;
          if (xx < left || xx >= right || yy < top || yy >= bottom) continue;
          final next = yy * width + xx;
          if (visited[next] == 0 && matches(next)) {
            visited[next] = 1;
            queue.add(next);
          }
        }
      }
    }
  }
  return owners;
}

typedef ConnectorPixelLayer = ({Uint8List png, Rect crop});
Future<List<ConnectorPixelLayer>?> extractConnectorPixels({
  required Uint8List original,
  required List<Rect> connectors,
  required List<Rect> subjects,
}) async {
  final source = await decodeCompletionImage(original);
  try {
    final width = source.width, height = source.height;
    final data = (await source.toByteData(format: ImageByteFormat.rawRgba))!;
    final pixels = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    final owners = await compute(assignConnectorPixels, (
      pixels: pixels,
      width: width,
      height: height,
      connectors: connectors,
      subjects: subjects,
    ));
    if (owners == null) return null;
    final layers = <ConnectorPixelLayer>[];
    for (var label = 0; label <= connectors.length; label++) {
      var left = width, top = height, right = 0, bottom = 0;
      for (var n = 0; n < owners.length; n++) {
        if (owners[n] == label && pixels[n * 4 + 3] > 0) {
          final x = n % width, y = n ~/ width;
          left = math.min(left, x);
          right = math.max(right, x + 1);
          top = math.min(top, y);
          bottom = math.max(bottom, y + 1);
        }
      }
      if (right <= left || bottom <= top) return null;
      // Keep the base's exact original transform and context, including marks
      // unrelated to the arrows. Only arrow layers get tight integer crops.
      if (label == 0) {
        left = 0;
        top = 0;
        right = width;
        bottom = height;
      }
      final w = right - left, h = bottom - top, owned = Uint8List(w * h * 4);
      for (var y = top; y < bottom; y++) {
        for (var x = left; x < right; x++) {
          final n = y * width + x;
          if (owners[n] == label) {
            final dest = ((y - top) * w + x - left) * 4;
            owned.setRange(dest, dest + 4, pixels, n * 4);
          }
        }
      }
      final buffer = await ImmutableBuffer.fromUint8List(owned);
      try {
        final descriptor = ImageDescriptor.raw(
          buffer,
          width: w,
          height: h,
          pixelFormat: PixelFormat.rgba8888,
        );
        try {
          final codec = await descriptor.instantiateCodec();
          try {
            final image = (await codec.getNextFrame()).image;
            try {
              layers.add((
                png: await encodeCompletionImage(image),
                crop: Rect.fromLTWH(
                  left / width,
                  top / height,
                  w / width,
                  h / height,
                ),
              ));
            } finally {
              image.dispose();
            }
          } finally {
            codec.dispose();
          }
        } finally {
          descriptor.dispose();
        }
      } finally {
        buffer.dispose();
      }
    }
    return List.unmodifiable(layers);
  } finally {
    source.dispose();
  }
}
