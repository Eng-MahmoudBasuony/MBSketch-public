import 'package:flutter/material.dart';

import '../../../../../core/document/domain/drawing_hands.dart';
import '../../../../design_system/presentation/images/app_image.dart';

/// Fits the rotated source bounds without cropping or resampling the asset.
class DrawingHandPreview extends StatelessWidget {
  const DrawingHandPreview({super.key, required this.hand});
  final DrawingHand hand;

  @override
  Widget build(BuildContext context) {
    final image = AppImage.asset(
      'assets/hands/${hand.asset}.png',
      fit: BoxFit.contain,
    );
    if (hand.rotation == 0) return image;
    final bounds = hand.previewBounds;
    return FittedBox(
      fit: BoxFit.contain,
      child: SizedBox(
        width: bounds.width,
        height: bounds.height,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: -bounds.left,
              top: -bounds.top,
              width: hand.sourceSize.width,
              height: hand.sourceSize.height,
              child: Transform.rotate(
                angle: hand.rotation,
                alignment: Alignment.topLeft,
                child: image,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
