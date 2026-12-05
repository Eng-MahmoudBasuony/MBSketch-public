import 'package:flutter/material.dart';

import '../../../../core/document/domain/project.dart';
import '../../domain/drawing_geometry.dart';
import 'drawing_shape_editor.dart';
import '../../domain/drawing_stroke.dart';
import '../../domain/editable_drawing.dart';
import 'widgets/drawing_stroke_editor.dart';

/// Drafts stay local until Apply; a cancellation never enters document history.
Future<Graphic?> showDrawingElementEditor(
  BuildContext context,
  Graphic graphic,
) async {
  final style = DrawingGeometry.styleOf(graphic);
  if (style == null) return null;
  final descriptor = EditableDrawing.of(graphic);
  if (descriptor != null) {
    var width = style.width;
    var color = style.color;
    final options = await showDialog<DrawingShapeOptions>(
      context: context,
      builder: (_) => DrawingShapeEditor(
        drawing: descriptor,
        onWidthApplied: (v) => width = v,
        onColorApplied: (v) => color = v,
      ),
    );
    if (options == null) return null;
    return DrawingGeometry.withColor(
      DrawingGeometry.withWidth(descriptor.apply(graphic, options), width),
      color,
    );
  }
  final updatedStyle = await showDialog<DrawingStyle>(
    context: context,
    builder: (_) => DrawingStrokeEditor(graphic: graphic, style: style),
  );
  return updatedStyle == null
      ? null
      : DrawingGeometry.withColor(
          DrawingGeometry.withWidth(graphic, updatedStyle.width),
          updatedStyle.color,
        );
}
