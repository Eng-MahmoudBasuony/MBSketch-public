import 'package:flutter/material.dart';

import '../../assets/brand_assets.dart';
import '../images/app_image.dart';

abstract final class BrandPalette {
  static const textColors = [
    0xff000000,
    0xffffffff,
    0xffe53935,
    0xff1e88e5,
    0xff43a047,
    0xfffb8c00,
    0xff8e24aa,
    0xff6d4c41,
  ];
  static const blue = Color(0xff0052d4);
  static const sky = Color(0xff6fb1fc);
  static const gold = Color(0xffffd000);
  static const slate = Color(0xff111625);
}

/// Shared approved identity, using the same artwork as the opening.
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.size = 240, this.showName = true});
  final double size;
  final bool showName;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'MBSketch',
    image: true,
    child: _BrandImage(
      asset: showName ? BrandAssets.wordmark : BrandAssets.symbol,
      width: size,
      height: showName ? size / BrandAssets.wordmarkAspectRatio : size,
    ),
  );
}

/// Wordmark artwork retains the approved letterforms at every UI size.
class BrandWordmark extends StatelessWidget {
  const BrandWordmark({super.key, this.fontSize = 32});
  final double fontSize;
  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: 'MBSketch',
    child: _BrandImage(
      asset: BrandAssets.wordmark,
      width:
          fontSize *
          BrandAssets.wordmarkDisplayScale *
          BrandAssets.wordmarkAspectRatio,
      height: fontSize * BrandAssets.wordmarkDisplayScale,
    ),
  );
}

class _BrandImage extends StatelessWidget {
  const _BrandImage({
    required this.asset,
    required this.width,
    required this.height,
  });
  final String asset;
  final double width, height;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Theme.of(context).brightness == Brightness.light
          ? Theme.of(context).colorScheme.inverseSurface
          : null,
      borderRadius: BorderRadius.circular(8),
    ),
    child: AppImage.asset(
      asset,
      width: width,
      height: height,
      fit: BoxFit.contain,
      excludeFromSemantics: true,
    ),
  );
}
