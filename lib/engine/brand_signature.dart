import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/services.dart';

import '../domain/project.dart';
import 'artwork.dart';

import '../infrastructure/personal_brand_assets.dart';

/// Original personal signature, preserving the existing optional-brand footprint.
class BrandSignature {
  static Artwork? _art;
  static Future<void>? _loading;
  static Future<void> ensureLoaded() => _loading ??= _load();
  static Future<void> _load() async {
    final store = ArtworkStore();
    try {
      final svg = await rootBundle.loadString(PersonalBrandAssets.signature);
      // This tiny immutable artwork is retained for the application lifetime.
      _art = await store.load(Graphic(svg: svg));
    } catch (_) {
      store.dispose();
      _loading = null;
      rethrow;
    }
  }

  static Rect bounds(Size size, String corner) {
    final width = math.min(size.width * .06, size.height * .11);
    final height = width * 325 / 455;
    return Rect.fromLTWH(
      corner.endsWith('Left') ? size.width * .025 : size.width * .975 - width,
      corner.startsWith('top')
          ? size.height * .025
          : size.height * .975 - height,
      width,
      height,
    );
  }

  static void paint(Canvas canvas, Size size, ProjectSettings settings) {
    final art = _art;
    if (!settings.showBrand || art == null || size.isEmpty) return;
    final rect = bounds(size, settings.brandCorner);
    canvas.saveLayer(rect, Paint()..color = const Color(0xa6ffffff));
    canvas.translate(rect.left, rect.top);
    canvas.scale(rect.width / art.size.width, rect.height / art.size.height);
    canvas.drawPicture(art.picture);
    canvas.restore();
  }
}
