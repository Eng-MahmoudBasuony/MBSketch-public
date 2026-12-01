import 'dart:ui';

import '../../../core/document/domain/project.dart';
import 'drawing_stroke.dart';

/// Optional provenance for our own templates. Imported/legacy artwork is intact.
class EditableDrawing {
  const EditableDrawing(this.stroke);
  static const key = 'FlutterDrawingShape';
  final DrawingStroke stroke;
  bool get isArrow =>
      stroke.tool == DrawingTool.arrow ||
      stroke.tool == DrawingTool.curvedArrow;
  bool get hasCurve => stroke.tool != DrawingTool.arrow;
  static bool supports(DrawingTool tool) => const {
    DrawingTool.arrow,
    DrawingTool.curvedArrow,
    DrawingTool.singleUnderline,
    DrawingTool.doubleUnderline,
    DrawingTool.wavyUnderline,
    DrawingTool.flourish,
    DrawingTool.bracket,
    DrawingTool.underbrace,
  }.contains(tool);

  static EditableDrawing? of(Graphic graphic) {
    final data = graphic.sourceJson[key];
    if (data is! Map ||
        data['version'] != 1 ||
        graphic.svg == null ||
        !graphic.svg!.contains('data-mbsketch-reveal="centerline"')) {
      return null;
    }
    final tool = DrawingTool.values
        .where((t) => t.name == data['tool'])
        .firstOrNull;
    if (tool == null || !supports(tool)) return null;
    final color = data['color'], width = data['width'];
    final curvature = data['curvature'], head = data['headScale'];
    final points = data['points'];
    bool valid(Object? v, double min, double max) =>
        v is num && v.isFinite && v >= min && v <= max;
    if (color is! int ||
        color < 0 ||
        color > 0xffffffff ||
        !valid(width, 1, 24) ||
        !valid(curvature, 0, 2) ||
        !valid(head, .4, 2.4) ||
        data['reverse'] is! bool ||
        points is! List ||
        points.length != 2) {
      return null;
    }
    final parsed = <Offset>[];
    for (final point in points) {
      if (point is! List ||
          point.length != 2 ||
          !valid(point[0], -1e7, 1e7) ||
          !valid(point[1], -1e7, 1e7)) {
        return null;
      }
      parsed.add(
        Offset((point[0] as num).toDouble(), (point[1] as num).toDouble()),
      );
    }
    if ((parsed.first - parsed.last).distance <= .5) return null;
    return EditableDrawing(
      DrawingStroke(
        tool: tool,
        style: DrawingStyle(color: color, width: (width as num).toDouble()),
        points: parsed,
        options: DrawingShapeOptions(
          curvature: (curvature as num).toDouble(),
          headScale: (head as num).toDouble(),
          reverse: data['reverse'] as bool,
        ),
      ),
    );
  }

  Map<String, dynamic> toJson() => {
    'version': 1,
    'tool': stroke.tool.name,
    'color': stroke.style.color,
    'width': stroke.style.width,
    'curvature': stroke.options.curvature,
    'headScale': stroke.options.headScale,
    'reverse': stroke.options.reverse,
    'points': [
      for (final p in [stroke.points.first, stroke.points.last]) [p.dx, p.dy],
    ],
  };

  DrawingStroke withOptions(DrawingShapeOptions options) => DrawingStroke(
    tool: stroke.tool,
    style: stroke.style,
    points: stroke.points,
    options: options,
  );
}
