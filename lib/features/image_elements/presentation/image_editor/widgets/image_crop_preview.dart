import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/rendering/artwork.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../layers/presentation/layer_panel/widgets/layer_header.dart';
import '../../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

/// Owns pointer geometry only; the draft owner receives normalized crop intent.
class ImageCropPreview extends StatefulWidget {
  const ImageCropPreview({
    super.key,
    required this.artwork,
    required this.crop,
    required this.onChanged,
  });
  final Future<Artwork> artwork;
  final Rect crop;
  final ValueChanged<Rect> onChanged;
  @override
  State<ImageCropPreview> createState() => _ImageCropPreviewState();
}

class _ImageCropPreviewState extends State<ImageCropPreview> {
  Offset? anchor;
  @override
  Widget build(BuildContext context) => FutureBuilder<Artwork>(
    future: widget.artwork,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return AppText(context.l10n.couldNotLoadImage);
      }
      if (!snapshot.hasData) {
        return const AppLinearProgressIndicator();
      }
      final art = snapshot.data!;
      return LayoutBuilder(
        builder: (context, constraints) {
          final width = math.min(
            constraints.maxWidth,
            280 * art.size.aspectRatio,
          );
          final size = Size(width, width / art.size.aspectRatio);
          Offset point(Offset p) => Offset(
            (p.dx / size.width).clamp(0, 1),
            (p.dy / size.height).clamp(0, 1),
          );
          void updateCrop(Offset position) {
            if (anchor == null) return;
            final next = Rect.fromPoints(anchor!, point(position));
            if (next.width >= .01 && next.height >= .01) {
              widget.onChanged(next);
            }
          }

          return Center(
            child: SizedBox.fromSize(
              size: size,
              child: GestureDetector(
                key: const ValueKey('image-crop-preview'),
                onPanDown: (d) => anchor = point(d.localPosition),
                onPanStart: (d) => updateCrop(d.localPosition),
                onPanUpdate: (d) => updateCrop(d.localPosition),
                onPanEnd: (_) => anchor = null,
                onPanCancel: () => anchor = null,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CustomPaint(painter: LayerThumbnailPainter(art)),
                    CustomPaint(
                      painter: _CropPainter(
                        widget.crop,
                        Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}

class _CropPainter extends CustomPainter {
  const _CropPainter(this.crop, this.color);
  final Rect crop;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(
      crop.left * size.width,
      crop.top * size.height,
      crop.width * size.width,
      crop.height * size.height,
    );
    final outside = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRect(rect);
    canvas.drawPath(outside, Paint()..color = Colors.black54);
    canvas.drawRect(
      rect,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_CropPainter old) =>
      crop != old.crop || color != old.color;
}
