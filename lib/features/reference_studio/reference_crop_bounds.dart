import 'dart:typed_data';
import 'dart:ui';

/// Compute all boundary candidates off the editor isolate in one transfer.
List<Rect> completeReferenceCrops(Map<String, Object> input) {
  final crops = input['crops'] as List<Rect>,
      enabled = input['enabled'] as List<bool>;
  return [
    for (var i = 0; i < crops.length; i++)
      enabled[i]
          ? completeReferenceCrop(
              input['pixels'] as Uint8List,
              input['width'] as int,
              input['height'] as int,
              crops[i],
            )
          : crops[i],
  ];
}

/// Complete ink components cut by an automatic proposal's rectangle. Search is
/// bounded in source pixels; manual selections are never passed here. This
/// recovers glyph tails and narrow borders, not unrelated distant artwork.
Rect completeReferenceCrop(Uint8List pixels, int width, int height, Rect crop) {
  final ink = _completeReferenceCrop(pixels, width, height, crop, false);
  final colour = _completeReferenceCrop(pixels, width, height, crop, true);
  final softInk = _completeReferenceCrop(
    pixels,
    width,
    height,
    crop,
    false,
    soft: true,
  );
  return ink.expandToInclude(colour).expandToInclude(softInk);
}

Rect _completeReferenceCrop(
  Uint8List pixels,
  int width,
  int height,
  Rect crop,
  bool colour, {
  bool soft = false,
}) {
  final margin = (height * .06).ceil().clamp(4, 64);
  final left = (crop.left * width).floor().clamp(0, width - 1);
  final top = (crop.top * height).floor().clamp(0, height - 1);
  final right = (crop.right * width).ceil().clamp(left + 1, width);
  final bottom = (crop.bottom * height).ceil().clamp(top + 1, height);
  final bounds = Rect.fromLTRB(
    (left - margin).clamp(0, width).toDouble(),
    (top - margin).clamp(0, height).toDouble(),
    (right + margin).clamp(0, width).toDouble(),
    (bottom + margin).clamp(0, height).toDouble(),
  );
  bool ink(int n) {
    final i = n * 4, a = pixels[i + 3];
    final channels = [pixels[i], pixels[i + 1], pixels[i + 2]]..sort();
    final light =
        .2126 * pixels[i] + .7152 * pixels[i + 1] + .0722 * pixels[i + 2];
    if (soft) {
      return a >= 96 &&
          a < 224 &&
          channels.last - channels.first <= 24 &&
          light < 145;
    }
    if (colour) return a > 200 && channels.last - channels.first > 24;
    return a > 200 &&
        (light < 145 || (channels.last - channels.first <= 12 && light < 210));
  }

  final seen = Uint8List(width * height);
  final seeds = <int>[
    for (var x = left; x < right; x++) ...[
      top * width + x,
      (bottom - 1) * width + x,
    ],
    for (var y = top; y < bottom; y++) ...[
      y * width + left,
      y * width + right - 1,
    ],
  ];
  var l = left, r = right, t = top, b = bottom;
  for (final seed in seeds) {
    if (seen[seed] != 0 || !ink(seed)) continue;
    final queue = <int>[seed];
    seen[seed] = 1;
    var cl = left, cr = right, ct = top, cb = bottom;
    var escapes = false, inside = 0;
    for (var head = 0; head < queue.length; head++) {
      final n = queue[head], x = n % width, y = n ~/ width;
      if (x >= left && x < right && y >= top && y < bottom) inside++;
      if (x < cl) cl = x;
      if (x + 1 > cr) cr = x + 1;
      if (y < ct) ct = y;
      if (y + 1 > cb) cb = y + 1;
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          final xx = x + dx, yy = y + dy;
          if (xx < 0 || xx >= width || yy < 0 || yy >= height) continue;
          final next = yy * width + xx;
          if (!ink(next)) continue;
          if (!bounds.contains(Offset(xx.toDouble(), yy.toDouble()))) {
            escapes = true;
          } else if (seen[next] == 0) {
            seen[next] = 1;
            queue.add(next);
          }
        }
      }
    }
    // Components that continue into another object are not clipped glyphs.
    // Reject that component alone: other disconnected letters may be sound.
    if (escapes ||
        inside < queue.length * .5 ||
        (cr - cl) * (cb - ct) > (right - left) * (bottom - top) * 1.65) {
      continue;
    }
    if (cl < l) l = cl;
    if (cr > r) r = cr;
    if (ct < t) t = ct;
    if (cb > b) b = cb;
  }
  // A tiny detail connected to a broad dark panel is ambiguous, not a
  // clipped glyph. Keep its reviewed bounds instead of consuming the frame.
  if ((r - l) * (b - t) > (right - left) * (bottom - top) * 1.65) return crop;
  // Keep source-pixel alignment, including the antialiased edge around ink.
  return Rect.fromLTRB(
    (l - 2).clamp(0, width) / width,
    (t - 2).clamp(0, height) / height,
    (r + 2).clamp(0, width) / width,
    (b + 2).clamp(0, height) / height,
  );
}
