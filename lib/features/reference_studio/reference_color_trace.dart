import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

/// Pixel-boundary vector paths preserve fine raster texture at source resolution.
/// Six-bit channel rounding changes each channel by at most two levels. Adjacent
/// equal runs merge into rectangles; disjoint rectangles share one colour path.
/// No image is embedded and no small detail is deleted to meet a path budget.
const detailedColorTrace = 'pixel-boundary-v1';

Future<String> detailedReferenceColors(
  Uint8List png, {
  bool exactColors = false,
}) async {
  final codec = await ui.instantiateImageCodec(png);
  final image = (await codec.getNextFrame()).image;
  codec.dispose();
  try {
    final raw = (await image.toByteData(
      format: ui.ImageByteFormat.rawStraightRgba,
    ))!;
    return await compute(traceColorPixels, {
      'pixels': raw.buffer.asUint8List(raw.offsetInBytes, raw.lengthInBytes),
      'width': image.width,
      'height': image.height,
      'exactColors': exactColors,
    });
  } finally {
    image.dispose();
  }
}

String traceColorPixels(Map<String, Object> input) {
  final pixels = input['pixels'] as Uint8List;
  final width = input['width'] as int, height = input['height'] as int;
  if (width <= 0 || height <= 0 || pixels.length != width * height * 4) {
    throw const FormatException('Invalid image dimensions');
  }
  // Flat diagrams retain their exact palette; only richly textured images
  // need bounded colour grouping to avoid one paint per almost-equal pixel.
  final palette = <int>{};
  for (var i = 0; i < pixels.length && palette.length <= 1024; i += 4) {
    if (pixels[i + 3] == 0) continue;
    palette.add(
      pixels[i] << 24 |
          pixels[i + 1] << 16 |
          pixels[i + 2] << 8 |
          pixels[i + 3],
    );
  }
  final quantize = input['exactColors'] != true && palette.length > 1024;
  int channel(int v) => quantize ? ((v + 2) ~/ 4 * 4).clamp(0, 255) : v;
  int colorAt(int x, int y) {
    final i = (y * width + x) * 4, alpha = pixels[i + 3];
    if (alpha == 0) return 0;
    return channel(pixels[i]) << 24 |
        channel(pixels[i + 1]) << 16 |
        channel(pixels[i + 2]) << 8 |
        alpha;
  }

  final colors = <int, StringBuffer>{};
  var active = <(int, int, int), (int, int)>{};
  void finish((int, int, int) run, (int, int) rect) {
    final buffer = colors.putIfAbsent(run.$3, StringBuffer.new);
    buffer.write('M${run.$1} ${rect.$1}h${run.$2}v${rect.$2}h-${run.$2}Z');
  }

  for (var y = 0; y < height; y++) {
    final next = <(int, int, int), (int, int)>{};
    var x = 0;
    while (x < width) {
      final start = x, color = colorAt(x, y);
      while (++x < width && colorAt(x, y) == color) {}
      if (color == 0) continue;
      final key = (start, x - start, color),
          previous = active.remove((start, x - start, color));
      next[key] = previous == null ? (y, 1) : (previous.$1, previous.$2 + 1);
    }
    active.forEach(finish);
    active = next;
  }
  active.forEach(finish);
  final svg = StringBuffer(
    '<svg xmlns="http://www.w3.org/2000/svg" width="$width" height="$height" '
    'data-mbsketch-color-trace="$detailedColorTrace">',
  );
  for (final entry in colors.entries) {
    final rgb = (entry.key >> 8).toRadixString(16).padLeft(6, '0');
    final alpha = entry.key & 255;
    svg.write('<path fill="#$rgb"');
    if (alpha != 255) {
      svg.write(' fill-opacity="${(alpha / 255).toStringAsFixed(6)}"');
    }
    svg.write(' d="${entry.value}"/>');
  }
  svg.write('</svg>');
  return svg.toString();
}
