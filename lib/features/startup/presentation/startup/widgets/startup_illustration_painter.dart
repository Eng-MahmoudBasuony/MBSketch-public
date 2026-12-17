part of 'startup_illustration.dart';

class StartupIllustrationPainter extends CustomPainter {
  StartupIllustrationPainter(this.artwork, this.clock)
    : loaded = artwork.isReady,
      super(repaint: clock);
  final bool loaded;
  final StartupArtwork artwork;
  final Animation<double> clock;

  void _image(Canvas canvas, ui.Image? image, Rect bounds) {
    if (image == null) return;
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      bounds,
      Paint()..filterQuality = FilterQuality.high,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final geometry = StartupIllustrationGeometry.size;
    // Cover paper independently; artwork composition uses contain to stay intact.
    final paper = artwork.paper;
    if (paper != null) {
      paintImage(
        canvas: canvas,
        rect: Offset.zero & size,
        image: paper,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.high,
      );
    }
    final scale = math.min(
      size.width / geometry.width,
      size.height / geometry.height,
    );
    canvas.save();
    canvas.translate(
      (size.width - geometry.width * scale) / 2,
      (size.height - geometry.height * scale) / 2,
    );
    canvas.scale(scale);
    _image(canvas, artwork.logo, StartupIllustrationGeometry.logo);
    final progress = StartupIllustrationGeometry.progress(clock.value);
    if (progress > 0 && progress < 1) {
      canvas.saveLayer(StartupIllustrationGeometry.stroke, Paint());
      _image(canvas, artwork.stroke, StartupIllustrationGeometry.stroke);
      canvas.saveLayer(
        StartupIllustrationGeometry.stroke,
        Paint()..blendMode = BlendMode.dstIn,
      );
      canvas.drawPath(
        StartupIllustrationGeometry.metric.extractPath(
          0,
          StartupIllustrationGeometry.metric.length * progress,
        ),
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = StartupIllustrationGeometry.revealWidth
          ..strokeCap = StrokeCap.butt,
      );
      canvas.restore();
      canvas.restore();
    } else if (progress == 1) {
      _image(canvas, artwork.stroke, StartupIllustrationGeometry.stroke);
    }
    final tangent = StartupIllustrationGeometry.tangent(progress);
    final finalTangent = StartupIllustrationGeometry.tangent(1);
    canvas.save();
    canvas.translate(tangent.position.dx, tangent.position.dy);
    // Preserve exact reference pencil angle at the final point; travel follows
    // the local tangent rather than rotating an unrelated icon about its center.
    canvas.rotate(
      math.atan2(tangent.vector.dy, tangent.vector.dx) -
          math.atan2(finalTangent.vector.dy, finalTangent.vector.dx),
    );
    _image(
      canvas,
      artwork.pencil,
      StartupIllustrationGeometry.pencil.shift(
        -StartupIllustrationGeometry.pencilTip,
      ),
    );
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(StartupIllustrationPainter oldDelegate) =>
      artwork != oldDelegate.artwork ||
      clock != oldDelegate.clock ||
      loaded != oldDelegate.loaded;
}

class _StartupArtworkSurface extends StatelessWidget {
  const _StartupArtworkSurface(this.artwork, this.clock);
  final StartupArtwork artwork;
  final Animation<double> clock;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        painter: StartupIllustrationPainter(artwork, clock),
        size: Size.infinite,
      ),
    ),
  );
}
