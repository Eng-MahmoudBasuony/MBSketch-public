import 'package:flutter/material.dart';

import '../../../domain/drawing_geometry.dart';
import '../../../domain/drawing_stroke.dart';

/// Reuses saved-ink geometry and caches only a tiny thumbnail in its painter.
class DrawingPresetPreview extends StatelessWidget {
  const DrawingPresetPreview({
    super.key,
    required this.tool,
    required this.color,
  });
  final DrawingTool tool;
  final Color color;
  @override
  Widget build(BuildContext context) =>
      RepaintBoundary(child: CustomPaint(painter: _PresetPainter(tool, color)));
}

class _PresetPainter extends CustomPainter {
  _PresetPainter(this.tool, this.color);
  final DrawingTool tool;
  final Color color;
  Size? _size;
  Path? _path;
  @override
  void paint(Canvas canvas, Size size) {
    if (_size != size) {
      _size = size;
      _path = DrawingGeometry.fromStroke(
        DrawingStroke(
          tool: tool,
          style: const DrawingStyle(width: 2),
          points: [const Offset(5, 7), Offset(size.width - 5, size.height - 7)],
        ),
        includeSvgData: false,
      ).path;
    }
    canvas.drawPath(
      _path!,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_PresetPainter old) =>
      old.tool != tool || old.color != color;
}
