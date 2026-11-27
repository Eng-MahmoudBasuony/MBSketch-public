import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

/// Remove only near-white neutral paper connected to the outer image edge.
/// Enclosed whites, coloured highlights and darker shading remain untouched.
/// This is deliberately conservative; it is not semantic object segmentation.
Uint8List clearExteriorPaper(Map<String, Object> input) {
  final pixels = Uint8List.fromList(input['pixels'] as Uint8List);
  final width = input['width'] as int, height = input['height'] as int;
  if (width <= 0 || height <= 0 || pixels.length != width * height * 4) {
    throw const FormatException('Invalid image dimensions');
  }
  final seen = Uint8List(width * height);
  final queue = Int32List(width * height);
  var head = 0, tail = 0;
  void visit(int n) {
    if (seen[n] != 0) return;
    seen[n] = 1;
    final i = n * 4;
    final r = pixels[i], g = pixels[i + 1], b = pixels[i + 2];
    final low = r < g ? (r < b ? r : b) : (g < b ? g : b);
    final high = r > g ? (r > b ? r : b) : (g > b ? g : b);
    if (pixels[i + 3] == 0 ||
        (pixels[i + 3] == 255 && low >= 180 && high - low <= 12)) {
      queue[tail++] = n;
    }
  }

  for (var x = 0; x < width; x++) {
    visit(x);
    visit((height - 1) * width + x);
  }
  for (var y = 0; y < height; y++) {
    visit(y * width);
    visit(y * width + width - 1);
  }
  while (head < tail) {
    final n = queue[head++], x = n % width;
    final i = n * 4;
    // Walk through light neutral shading to reach exterior paper between
    // hatch marks, but keep the shading pixels themselves.
    if (pixels[i + 3] == 0 ||
        (pixels[i] >= 238 && pixels[i + 1] >= 238 && pixels[i + 2] >= 238)) {
      pixels.fillRange(i, i + 4, 0);
    }
    if (x > 0) visit(n - 1);
    if (x + 1 < width) visit(n + 1);
    if (n >= width) visit(n - width);
    if (n + width < seen.length) visit(n + width);
  }
  return pixels;
}

Future<Uint8List> transparentReferencePng(Uint8List png) async {
  final codec = await ui.instantiateImageCodec(png);
  final image = (await codec.getNextFrame()).image;
  codec.dispose();
  try {
    final raw = (await image.toByteData(
      format: ui.ImageByteFormat.rawStraightRgba,
    ))!;
    final pixels = await compute(_preparePixels, {
      'pixels': raw.buffer.asUint8List(raw.offsetInBytes, raw.lengthInBytes),
      'width': image.width,
      'height': image.height,
    });
    final ready = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      pixels,
      image.width,
      image.height,
      ui.PixelFormat.rgba8888,
      ready.complete,
    );
    final result = await ready.future;
    try {
      return (await result.toByteData(format: ui.ImageByteFormat.png))!.buffer
          .asUint8List();
    } finally {
      result.dispose();
    }
  } finally {
    image.dispose();
  }
}

Uint8List _preparePixels(Map<String, Object> input) {
  final pixels = clearExteriorPaper(input);
  // decodeImageFromPixels expects premultiplied channels.
  for (var i = 0; i < pixels.length; i += 4) {
    final alpha = pixels[i + 3];
    for (var c = 0; c < 3; c++) {
      pixels[i + c] = (pixels[i + c] * alpha / 255).round();
    }
  }
  return pixels;
}
