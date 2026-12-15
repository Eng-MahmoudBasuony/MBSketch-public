import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../core/rendering/artwork.dart';
import '../../../../../core/rendering/board_background_painter.dart';
import '../../../../design_system/presentation/feedback/app_progress_indicator.dart';

/// Uses the store's cached future. Compact rows keep the previous image
/// during a refresh, while regular rows show explicit loading and error states.
class LayerThumbnail extends StatelessWidget {
  const LayerThumbnail.compact({
    super.key,
    required this.artworks,
    required this.graphic,
  }) : _compact = true;
  const LayerThumbnail.regular({
    super.key,
    required this.artworks,
    required this.graphic,
  }) : _compact = false;

  final ArtworkStore artworks;
  final Graphic graphic;
  final bool _compact;

  @override
  Widget build(BuildContext context) => FutureBuilder<Artwork>(
    future: artworks.load(graphic),
    builder: (context, snapshot) {
      if (!_compact && snapshot.connectionState != ConnectionState.done) {
        return const Center(
          child: SizedBox.square(
            dimension: 16,
            child: AppProgressIndicator(strokeWidth: 2),
          ),
        );
      }
      final artwork = snapshot.data;
      if (artwork != null) {
        return CustomPaint(painter: LayerThumbnailPainter(artwork));
      }
      if (_compact) return const Icon(Icons.image_outlined, size: 20);
      return const Center(child: Icon(Icons.broken_image_outlined));
    },
  );
}

class LayerThumbnailPainter extends CustomPainter {
  const LayerThumbnailPainter(this.artwork);
  final Artwork artwork;
  @override
  void paint(Canvas canvas, Size size) {
    BoardBackgroundPainter.checkerboard(canvas, size);
    final scale = math.min(
      (size.width - 12) / artwork.size.width,
      (size.height - 12) / artwork.size.height,
    );
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(
      (size.width - artwork.size.width * scale) / 2,
      (size.height - artwork.size.height * scale) / 2,
    );
    canvas.scale(scale);
    artwork.paint(canvas);
    canvas.restore();
  }

  @override
  bool shouldRepaint(LayerThumbnailPainter oldDelegate) =>
      !identical(artwork, oldDelegate.artwork);
}
