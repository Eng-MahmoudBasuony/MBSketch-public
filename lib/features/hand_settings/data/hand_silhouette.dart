import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

/// Alpha masks are sampled at bounded resolution. RGB never leaves the device.
final class HandSilhouette {
  HandSilhouette._(
    this.size,
    this.bounds,
    this._pixels,
    this._width,
    this._height,
  );
  final Size size;
  final Rect bounds;
  final ByteData _pixels;
  final int _width, _height;

  static Future<HandSilhouette?> read(Uint8List bytes) async {
    if (bytes.length < 24 || bytes[0] != 137) return null;
    final data = ByteData.sublistView(bytes);
    final w = data.getUint32(16), h = data.getUint32(20);
    if (w < 40 || h < 40 || math.max(w, h) > 16384 || w * h > 33554432) {
      return null;
    }
    final codec = await instantiateImageCodec(
      bytes,
      targetWidth: w >= h ? math.min(2048, w) : null,
      targetHeight: h > w ? math.min(2048, h) : null,
      allowUpscaling: false,
    );
    try {
      final image = (await codec.getNextFrame()).image;
      try {
        final x = image.width, y = image.height;
        final rgba = (await image.toByteData())!;
        int left = x, top = y, right = -1, bottom = -1, area = 0;
        for (int i = 0; i < x * y; i++) {
          if (rgba.getUint8(i * 4 + 3) < 96) continue;
          final col = i % x, row = i ~/ x;
          left = math.min(col, left);
          right = math.max(col, right);
          top = math.min(row, top);
          bottom = math.max(row, bottom);
          area++;
        }
        if (area < .025 * x * y ||
            area > .88 * x * y ||
            right - left < 25 ||
            bottom - top < 25) {
          return null;
        }
        return HandSilhouette._(
          Size(w.toDouble(), h.toDouble()),
          Rect.fromLTRB(
            left * w / x,
            top * h / y,
            (right + 1) * w / x,
            (bottom + 1) * h / y,
          ),
          rgba,
          x,
          y,
        );
      } finally {
        image.dispose();
      }
    } finally {
      codec.dispose();
    }
  }

  bool contains(Offset p) {
    final x = (p.dx * _width / size.width).floor(),
        y = (p.dy * _height / size.height).floor();
    return x >= 0 &&
        y >= 0 &&
        x < _width &&
        y < _height &&
        _pixels.getUint8(4 * (y * _width + x) + 3) >= 96;
  }

  double luminance(Offset point) {
    if (!contains(point)) return -1;
    final i =
        4 *
        ((point.dy * _height / size.height).floor() * _width +
            (point.dx * _width / size.width).floor());
    return (_pixels.getUint8(i) +
            2 * _pixels.getUint8(i + 1) +
            _pixels.getUint8(i + 2)) /
        4;
  }

  /// Extreme pixels from each scan line include the nib even at oblique angles.
  Iterable<Offset> get edges sync* {
    final sx = size.width / _width, sy = size.height / _height;
    Offset point(int x, int y) => Offset((x + .5) * sx, (y + .5) * sy);
    final top = List.filled(_width, -1), bottom = List.filled(_width, -1);
    for (var y = 0; y < _height; y++) {
      var first = -1, last = -1;
      for (var x = 0; x < _width; x++) {
        if (_pixels.getUint8((y * _width + x) * 4 + 3) < 96) continue;
        if (top[x] < 0) top[x] = y;
        bottom[x] = y;
        if (first < 0) first = x;
        last = x;
      }
      if (first >= 0) {
        yield point(first, y);
        yield point(last, y);
      }
    }
    for (var x = 0; x < _width; x++) {
      if (top[x] >= 0) {
        yield point(x, top[x]);
        yield point(x, bottom[x]);
      }
    }
  }
}
