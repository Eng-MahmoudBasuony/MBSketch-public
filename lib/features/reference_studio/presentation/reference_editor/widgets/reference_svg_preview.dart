import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../../../core/rendering/svg_paint.dart';
import '../../../../design_system/presentation/feedback/app_progress_indicator.dart';

/// Uses the shared SVG painter, including lossless batching for detailed traces.
class ReferenceSvgPreview extends StatefulWidget {
  const ReferenceSvgPreview({super.key, required this.svg});
  final String svg;
  @override
  State<ReferenceSvgPreview> createState() => _ReferenceSvgPreviewState();
}

class _ReferenceSvgPreviewState extends State<ReferenceSvgPreview> {
  late Future<({ui.Picture picture, ui.Size size})> future;
  ui.Picture? picture;
  int epoch = 0;
  void load() {
    final current = ++epoch;
    picture?.dispose();
    picture = null;
    future = SvgPaint(widget.svg, {}).load().then((value) {
      if (!mounted || current != epoch) {
        value.picture.dispose();
      } else {
        picture = value.picture;
      }
      return value;
    });
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void didUpdateWidget(covariant ReferenceSvgPreview old) {
    super.didUpdateWidget(old);
    if (old.svg != widget.svg) load();
  }

  @override
  void dispose() {
    epoch++;
    picture?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<({ui.Picture picture, ui.Size size})>(
        future: future,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Icon(Icons.error_outline));
          }
          if (!snapshot.hasData || picture == null) {
            return const Center(child: AppProgressIndicator());
          }
          return CustomPaint(
            painter: _SvgPreviewPainter(
              snapshot.data!.picture,
              snapshot.data!.size,
            ),
            size: Size.infinite,
          );
        },
      );
}

class _SvgPreviewPainter extends CustomPainter {
  _SvgPreviewPainter(this.picture, this.sourceSize);
  final ui.Picture picture;
  final Size sourceSize;
  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(
      size.width / sourceSize.width,
      size.height / sourceSize.height,
    );
    canvas.save();
    canvas.scale(scale);
    canvas.drawPicture(picture);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SvgPreviewPainter old) =>
      old.picture != picture;
}
