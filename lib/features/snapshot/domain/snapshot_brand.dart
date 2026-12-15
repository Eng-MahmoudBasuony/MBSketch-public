import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/rendering/assets/personal_brand_assets.dart';

/// Screenshot-only personal lockup with the original owner symbol and labels.
abstract final class SnapshotBrand {
  static Rect bounds(Size size, String corner) {
    final width = math.min(size.width * .14, size.height * .25);
    final height = width * 1.04;
    return Rect.fromLTWH(
      corner.endsWith('Left') ? size.width * .025 : size.width * .975 - width,
      corner.startsWith('top')
          ? size.height * .025
          : size.height * .975 - height,
      width,
      height,
    );
  }

  static Future<void> paint(Canvas canvas, Size size, String corner) async {
    final info = await vg.loadPicture(
      const SvgAssetLoader(PersonalBrandAssets.snapshot),
      null,
    );
    try {
      final rect = bounds(size, corner);
      final diameter = rect.width * .72;
      canvas.save();
      canvas.translate(rect.center.dx - diameter / 2, rect.top);
      canvas.scale(diameter / info.size.width, diameter / info.size.height);
      canvas.drawPicture(info.picture);
      canvas.restore();
      void label(String text, double top, double fontSize, FontWeight weight) {
        final painter = TextPainter(
          text: TextSpan(
            text: text,
            style: TextStyle(
              fontFamily: 'Outfit',
              fontSize: fontSize,
              height: 1,
              fontWeight: weight,
              color: const Color(0xff0c1230),
              // A light outline keeps the name readable on dark artwork too.
              shadows: const [Shadow(color: Color(0xffefecdc), blurRadius: 3)],
            ),
          ),
          textDirection: ui.TextDirection.ltr,
          textAlign: TextAlign.center,
          maxLines: 1,
        )..layout(maxWidth: rect.width);
        painter.paint(canvas, Offset(rect.center.dx - painter.width / 2, top));
        painter.dispose();
      }

      label(
        'Mahmoud Basuony',
        rect.top + diameter + rect.width * .025,
        rect.width * .102,
        FontWeight.w600,
      );
      label(
        'Software Engineer',
        rect.top + diameter + rect.width * .15,
        rect.width * .079,
        FontWeight.w400,
      );
    } finally {
      info.picture.dispose();
    }
  }
}
