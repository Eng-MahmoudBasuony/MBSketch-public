import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:path_drawing/path_drawing.dart';

import '../../../../core/document/domain/project.dart';
import '../../../../l10n/app_strings.dart';
import '../../domain/drawing_geometry.dart';
import '../drawing_palette/widgets/drawing_color_control.dart';
import 'drawing_shape_editor.dart';
import '../../domain/drawing_stroke.dart';
import '../../domain/editable_drawing.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/typography/app_text.dart';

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
    builder: (_) => _StrokeEditor(graphic: graphic, style: style),
  );
  return updatedStyle == null
      ? null
      : DrawingGeometry.withColor(
          DrawingGeometry.withWidth(graphic, updatedStyle.width),
          updatedStyle.color,
        );
}

class _StrokeEditor extends StatefulWidget {
  const _StrokeEditor({required this.graphic, required this.style});
  final Graphic graphic;
  final DrawingStyle style;
  @override
  State<_StrokeEditor> createState() => _StrokeEditorState();
}

class _StrokeEditorState extends State<_StrokeEditor> {
  late double width = widget.style.width;
  late int color = widget.style.color;
  // Parse the bounded pen path once, never on slider ticks or paints.
  late final Path path = parseSvgPathData(
    RegExp(r'<path d="([^"]*)"').firstMatch(widget.graphic.svg!)!.group(1)!,
  );
  @override
  Widget build(BuildContext context) => AppDialog.alert(
    title: AppText(context.l10n.editShape),
    content: SizedBox(
      width: 460,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppText(
              widget.graphic.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: ColoredBox(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: SizedBox(
                  height: 170,
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _StrokePreview(path, width, color),
                    ),
                  ),
                ),
              ),
            ),
            DrawingColorControl(
              color: color,
              onChanged: (v) => setState(() => color = v),
            ),
            const SizedBox(height: 12),
            AppText(
              '${context.l10n.drawingThickness} · ${width.toStringAsFixed(1)}',
            ),
            Slider(
              value: width,
              min: 1,
              max: 24,
              divisions: 46,
              onChanged: (v) => setState(() => width = v),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton.textIcon(
                onPressed: () => setState(() {
                  width = widget.style.width;
                  color = widget.style.color;
                }),
                icon: const Icon(Icons.restart_alt),
                label: AppText(context.l10n.resetShape),
              ),
            ),
          ],
        ),
      ),
    ),
    actions: [
      AppButton.text(
        onPressed: () => Navigator.pop(context),
        child: AppText(context.l10n.cancel),
      ),
      AppButton.primary(
        onPressed: () =>
            Navigator.pop(context, DrawingStyle(color: color, width: width)),
        child: AppText(context.l10n.apply),
      ),
    ],
  );
}

class _StrokePreview extends CustomPainter {
  _StrokePreview(this.path, this.width, this.color);
  final Path path;
  final double width;
  final int color;
  @override
  void paint(Canvas canvas, Size size) {
    final bounds = path.getBounds().inflate(width / 2);
    final scale = math.min(
      (size.width - 48) / math.max(1, bounds.width),
      (size.height - 48) / math.max(1, bounds.height),
    );
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale);
    canvas.translate(-bounds.center.dx, -bounds.center.dy);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = Color(color),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StrokePreview old) =>
      old.path != path || old.width != width || old.color != color;
}
