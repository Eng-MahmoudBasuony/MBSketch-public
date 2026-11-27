import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

import '../infrastructure/personal_brand_assets.dart';

/// The owner's original PNG, decoded once at its native resolution. Kept for
/// the application lifetime so preview, thumbnails and export share one image.
class ParchmentBackground {
  static const asset = PersonalBrandAssets.parchment;
  static const sourceSize = ui.Size(1672, 941);
  // An opaque, unbranded interior region: the paper now fills the canvas.
  static const paperSource = ui.Rect.fromLTRB(220, 180, 1300, 700);
  static const logoSource = ui.Rect.fromLTRB(1320, 690, 1555, 865);
  static const surround = ui.Color(0xff201d18);
  static ui.Image? _image;
  static Future<void>? _loading;

  static Future<void> ensureLoaded() => _loading ??= _load();
  static Future<void> _load() async {
    try {
      final data = await rootBundle.load(asset);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      try {
        _image = (await codec.getNextFrame()).image;
      } finally {
        codec.dispose();
      }
    } catch (_) {
      _loading = null;
      rethrow;
    }
  }

  static double _scale(ui.Size size) =>
      math.min(size.width / sourceSize.width, size.height / sourceSize.height);

  /// Cover the canvas with real paper texture, without transparent torn edges.
  static void _paper(ui.Canvas canvas, ui.Size size, ui.Paint paint) {
    final image = _image;
    if (image == null || size.isEmpty) return;
    final scale = math.max(
      size.width / paperSource.width,
      size.height / paperSource.height,
    );
    final source = ui.Rect.fromCenter(
      center: paperSource.center,
      width: size.width / scale,
      height: size.height / scale,
    );
    canvas.drawImageRect(image, source, ui.Offset.zero & size, paint);
  }

  static void paint(ui.Canvas canvas, ui.Size size) {
    canvas.drawRect(ui.Offset.zero & size, ui.Paint()..color = surround);
    _paper(canvas, size, ui.Paint()..filterQuality = ui.FilterQuality.high);
    paintBrand(canvas, size);
  }

  static ui.Rect logoBounds(ui.Size size) {
    final scale = _scale(size);
    return ui.Rect.fromLTWH(
      size.width - logoSource.width * scale,
      size.height - logoSource.height * scale,
      logoSource.width * scale,
      logoSource.height * scale,
    );
  }

  /// Print the original mark into the background, always behind user artwork.
  static void paintBrand(ui.Canvas canvas, ui.Size size) {
    final image = _image;
    if (image == null || size.isEmpty) return;
    final rect = logoBounds(size);
    final feather = 60 * _scale(size);
    canvas.saveLayer(rect, ui.Paint());
    canvas.drawImageRect(
      image,
      logoSource,
      rect,
      ui.Paint()..filterQuality = ui.FilterQuality.high,
    );
    for (final horizontal in [true, false]) {
      final extent = horizontal ? rect.width : rect.height;
      canvas.drawRect(
        rect,
        ui.Paint()
          ..blendMode = ui.BlendMode.dstIn
          ..shader = ui.Gradient.linear(
            rect.topLeft,
            horizontal ? rect.topRight : rect.bottomLeft,
            const [
              ui.Color(0x00ffffff),
              ui.Color(0xffffffff),
              ui.Color(0xffffffff),
            ],
            [0, feather / extent, 1],
          ),
      );
    }
    canvas.restore();
  }
}
