import 'dart:math' as math;
import 'dart:typed_data';

// Registration uses known high-contrast ink, not element names or scene positions.
const _inkThreshold = 140, _contrastThreshold = 60, _anchorLimit = 512;
const _minimumAnchors = 8, _distanceLimit = 6;
const _maximumMeanDistance = 1.5, _minimumMatchedFraction = .7;

typedef RepairAlignment = ({double sx, double sy, double dx, double dy});
const _identity = (sx: 1.0, sy: 1.0, dx: 0.0, dy: 0.0);

RepairAlignment registerRepairPixels(
  Uint8List source,
  Uint8List candidate,
  int width,
  int height,
) {
  if (width <= 0 ||
      height <= 0 ||
      source.length != width * height * 4 ||
      candidate.length != source.length) {
    throw const FormatException('Invalid registration pixels');
  }
  int gray(Uint8List pixels, int n) {
    final p = n * 4;
    return (pixels[p] + pixels[p + 1] + pixels[p + 2]) ~/ 3 +
        255 -
        pixels[p + 3];
  }

  bool edge(Uint8List pixels, int x, int y) {
    final n = y * width + x, value = gray(pixels, n);
    if (pixels[n * 4 + 3] < 200 || value >= _inkThreshold) return false;
    return (value - gray(pixels, n - 1)).abs() >= _contrastThreshold ||
        (value - gray(pixels, n + 1)).abs() >= _contrastThreshold ||
        (value - gray(pixels, n - width)).abs() >= _contrastThreshold ||
        (value - gray(pixels, n + width)).abs() >= _contrastThreshold;
  }

  final anchors = <int>[];
  final distances = Uint8List(width * height)
    ..fillRange(0, width * height, _distanceLimit);
  for (var y = 1; y < height - 1; y++) {
    for (var x = 1; x < width - 1; x++) {
      final n = y * width + x;
      if (edge(source, x, y)) anchors.add(n);
      if (edge(candidate, x, y)) distances[n] = 0;
    }
  }
  if (anchors.length < _minimumAnchors) {
    throw const FormatException('Insufficient stable repair anchors');
  }
  // Bounded Manhattan distance field avoids a neighborhood scan per trial.
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final n = y * width + x;
      if (x > 0) distances[n] = math.min(distances[n], distances[n - 1] + 1);
      if (y > 0) {
        distances[n] = math.min(distances[n], distances[n - width] + 1);
      }
    }
  }
  for (var y = height - 1; y >= 0; y--) {
    for (var x = width - 1; x >= 0; x--) {
      final n = y * width + x;
      if (x < width - 1) {
        distances[n] = math.min(distances[n], distances[n + 1] + 1);
      }
      if (y < height - 1) {
        distances[n] = math.min(distances[n], distances[n + width] + 1);
      }
    }
  }
  final stride = (anchors.length / _anchorLimit).ceil();
  final sample = [for (var i = 0; i < anchors.length; i += stride) anchors[i]];
  final cx = (width - 1) / 2, cy = (height - 1) / 2;
  ({double mean, double matched}) measure(RepairAlignment a) {
    var sum = 0, matched = 0;
    for (final n in sample) {
      final x = (((n % width) - cx - a.dx) / a.sx + cx).round();
      final y = (((n ~/ width) - cy - a.dy) / a.sy + cy).round();
      final distance = x >= 0 && y >= 0 && x < width && y < height
          ? distances[y * width + x]
          : _distanceLimit;
      sum += distance;
      if (distance <= 1) matched++;
    }
    return (mean: sum / sample.length, matched: matched / sample.length);
  }

  var best = _identity, score = measure(_identity);
  // Prefer identity on equal scores; avoid gratuitous changes to aligned art.
  void consider(RepairAlignment trial) {
    final measured = measure(trial);
    if (measured.mean < score.mean) {
      best = trial;
      score = measured;
    }
  }

  if (score.mean != 0) {
    // Resolve small pure translations before considering any scale change.
    // Otherwise sparse repeated frame edges can favor a distorted scale.
    final stepX = math.max(1, (width * .01).round());
    final stepY = math.max(1, (height * .01).round());
    final radiusX = (width * .04).ceil(), radiusY = (height * .04).ceil();
    for (var dx = -radiusX; dx <= radiusX; dx += stepX) {
      for (var dy = -radiusY; dy <= radiusY; dy += stepY) {
        consider((sx: 1.0, sy: 1.0, dx: dx.toDouble(), dy: dy.toDouble()));
      }
    }
  }
  if (score.mean != 0) {
    for (final sx in [.92, 1.0, 1.08]) {
      for (final sy in [.92, 1.0, 1.08]) {
        for (final dx in [-.04, 0.0, .04]) {
          for (final dy in [-.04, 0.0, .04]) {
            consider((sx: sx, sy: sy, dx: dx * width, dy: dy * height));
          }
        }
      }
    }
    final coarse = best;
    for (final sx in [-.02, 0.0, .02]) {
      for (final sy in [-.02, 0.0, .02]) {
        for (final dx in [-.02, -.01, 0.0, .01, .02]) {
          for (final dy in [-.02, -.01, 0.0, .01, .02]) {
            consider((
              sx: coarse.sx + sx,
              sy: coarse.sy + sy,
              dx: coarse.dx + dx * width,
              dy: coarse.dy + dy * height,
            ));
          }
        }
      }
    }
  }
  if (score.mean > _maximumMeanDistance ||
      score.matched < _minimumMatchedFraction) {
    throw const FormatException('Repair cannot be aligned reliably');
  }
  return best;
}

Uint8List alignedRepairPixels(
  Uint8List source,
  Uint8List candidate,
  int width,
  int height,
) {
  final alignment = registerRepairPixels(source, candidate, width, height);
  if (alignment == _identity) return candidate;
  final result = Uint8List(candidate.length);
  final cx = (width - 1) / 2, cy = (height - 1) / 2;
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final px = (x - cx - alignment.dx) / alignment.sx + cx,
          py = (y - cy - alignment.dy) / alignment.sy + cy;
      if (px < 0 || py < 0 || px >= width - 1 || py >= height - 1) continue;
      final ix = px.floor(), iy = py.floor(), fx = px - ix, fy = py - iy;
      final p = (iy * width + ix) * 4, out = (y * width + x) * 4;
      for (var c = 0; c < 4; c++) {
        result[out + c] =
            (candidate[p + c] * (1 - fx) * (1 - fy) +
                    candidate[p + 4 + c] * fx * (1 - fy) +
                    candidate[p + width * 4 + c] * (1 - fx) * fy +
                    candidate[p + width * 4 + 4 + c] * fx * fy)
                .round();
      }
    }
  }
  return result;
}
