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
  }
}
