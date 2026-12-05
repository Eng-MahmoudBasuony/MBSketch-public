import 'package:flutter/material.dart';

import '../../../../startup/data/startup_artwork_assets.dart';
import '../../../../startup/presentation/startup/widgets/startup_illustration.dart';
import '../../../../design_system/presentation/images/app_image.dart';

/// Same approved image layers as the opening, without owning its clock/audio.
class HomeBrand extends StatelessWidget {
  const HomeBrand({super.key});
  static final _bounds = StartupIllustrationGeometry.logo
      .expandToInclude(StartupIllustrationGeometry.stroke)
      .expandToInclude(StartupIllustrationGeometry.pencil);

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: 'MBSketch',
    child: ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Theme.of(context).brightness == Brightness.light
              ? Theme.of(context).colorScheme.inverseSurface
              : null,
          borderRadius: BorderRadius.circular(12),
        ),
        child: AspectRatio(
          aspectRatio: _bounds.width / _bounds.height,
          child: LayoutBuilder(
            builder: (context, box) {
              final scale = box.maxWidth / _bounds.width;
              Widget layer(String asset, Rect rect) => Positioned(
                left: (rect.left - _bounds.left) * scale,
                top: (rect.top - _bounds.top) * scale,
                width: rect.width * scale,
                height: rect.height * scale,
                child: AppImage.asset(asset, fit: BoxFit.fill),
              );
              return Stack(
                children: [
                  layer(
                    StartupArtworkAssets.logoAsset,
                    StartupIllustrationGeometry.logo,
                  ),
                  layer(
                    StartupArtworkAssets.strokeAsset,
                    StartupIllustrationGeometry.stroke,
                  ),
                  layer(
                    StartupArtworkAssets.pencilAsset,
                    StartupIllustrationGeometry.pencil,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}
