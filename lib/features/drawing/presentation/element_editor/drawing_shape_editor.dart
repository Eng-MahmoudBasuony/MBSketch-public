import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';

import '../../../../l10n/app_strings.dart';
import '../../domain/drawing_geometry.dart';
import '../drawing_palette/widgets/drawing_color_control.dart';
import '../../domain/drawing_stroke.dart';
import '../../domain/drawing_tool_catalog.dart';
import '../../domain/editable_drawing.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/typography/app_text.dart';

/// Local path-only drafts: no artwork cache, SVG parsing or project mutations.
class DrawingShapeEditor extends StatefulWidget {
  const DrawingShapeEditor({
    super.key,
    required this.drawing,
    this.onWidthApplied,
    this.onColorApplied,
  });
  final EditableDrawing drawing;
  final ValueChanged<double>? onWidthApplied;
  final ValueChanged<int>? onColorApplied;
  @override
  State<DrawingShapeEditor> createState() => _DrawingShapeEditorState();
}

class _DrawingShapeEditorState extends State<DrawingShapeEditor> {
  late DrawingShapeOptions options = widget.drawing.stroke.options;
  late double width = widget.drawing.stroke.style.width;
  late int color = widget.drawing.stroke.style.color;
  void change(DrawingShapeOptions value) => setState(() => options = value);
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
              context.localizeMessage(
                drawingToolLabel(widget.drawing.stroke.tool),
              ),
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: ColoredBox(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: LayoutBuilder(
                  builder: (context, box) {
                    final preview = _PreviewGeometry(
                      DrawingStroke(
                        tool: widget.drawing.stroke.tool,
                        style: DrawingStyle(color: color, width: width),
                        points: widget.drawing.stroke.points,
                        options: options,
                      ),
                      Size(box.maxWidth, 170),
                    );
                    return SizedBox(
                      height: 170,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: RepaintBoundary(
                              child: CustomPaint(
                                painter: _ShapePreview(preview),
                              ),
                            ),
                          ),
                          if (widget.drawing.hasCurve)
                            _handle(
                              context,
                              'Curvature',
                              Axis.vertical,
                              preview.curvePoint,
                              (delta) => change(
                                options.copyWith(
                                  curvature:
                                      (options.curvature -
                                              delta.dy /
                                                  60 *
                                                  (options.reverse ? -1 : 1))
                                          .clamp(0, 2)
                                          .toDouble(),
                                ),
                              ),
                            ),
                          if (widget.drawing.isArrow)
                            _handle(
                              context,
                              'Arrowhead size',
                              Axis.horizontal,
                              preview.headPoint,
                              (delta) => change(
                                options.copyWith(
                                  headScale:
                                      (options.headScale +
                                              delta.dx *
                                                  (options.reverse ? 1 : -1) /
                                                  math.max(
                                                    20,
                                                    (preview.tipPoint.dx -
                                                            preview
                                                                .headPoint
                                                                .dx)
                                                        .abs(),
                                                  ) *
                                                  options.headScale)
                                          .clamp(.4, 2.4)
                                          .toDouble(),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 8),
            AppText.caption(context.l10n.dragHandlesUseControlsBelow),
            DrawingColorControl(
              color: color,
              onChanged: (v) => setState(() => color = v),
            ),
            if (widget.onWidthApplied != null) ...[
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: AppText(
                  '${context.l10n.drawingThickness} · ${width.toStringAsFixed(1)}',
                ),
              ),
              Slider(
                value: width,
                min: 1,
                max: 24,
                divisions: 46,
                onChanged: (v) => setState(() => width = v),
              ),
            ],
            if (widget.drawing.hasCurve)
              _slider(
                'Curvature',
                options.curvature,
                0,
                2,
                (v) => change(options.copyWith(curvature: v)),
              ),
            if (widget.drawing.isArrow) ...[
              _slider(
                'Arrowhead size',
                options.headScale,
                .4,
                2.4,
                (v) => change(options.copyWith(headScale: v)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: AppText(context.l10n.reverseArrowDirection),
                value: options.reverse,
                onChanged: (v) => change(options.copyWith(reverse: v)),
              ),
            ],
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton.textIcon(
                onPressed: () => setState(() {
                  options = const DrawingShapeOptions();
                  width = widget.drawing.stroke.style.width;
                  color = widget.drawing.stroke.style.color;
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
        onPressed: () {
          widget.onWidthApplied?.call(width);
          widget.onColorApplied?.call(color);
          Navigator.pop(context, options);
        },
        child: AppText(context.l10n.apply),
      ),
    ],
  );

  Widget _slider(
    String label,
    double value,
    double min,
    double max,
    ValueChanged<double> change,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: AppText(
          '${context.localizeMessage(label)} · ${(value * 100).round()}%',
        ),
      ),
      Slider(
        value: value,
        min: min,
        max: max,
        divisions: 40,
        semanticFormatterCallback: (v) => '${(v * 100).round()}%',
        onChanged: change,
      ),
    ],
  );

  Widget _handle(
    BuildContext context,
    String label,
    Axis axis,
    Offset point,
    ValueChanged<Offset> change,
  ) => Positioned(
    left: point.dx - 20,
    top: point.dy - 20,
    child: Tooltip(
      message: context.localizeMessage(label),
      child: Semantics(
        label: context.localizeMessage(label),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragUpdate: axis == Axis.vertical
              ? (d) => change(d.delta)
              : null,
          onHorizontalDragUpdate: axis == Axis.horizontal
              ? (d) => change(d.delta)
              : null,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Center(
              child: Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Theme.of(context).colorScheme.primary,
                  border: Border.all(
                    color: Theme.of(context).colorScheme.surface,
                    width: 2,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// A single draft path and fitting transform drive paint and handle placement.
class _PreviewGeometry {
  _PreviewGeometry(this.stroke, this.size) {
    path = DrawingGeometry.fromStroke(stroke, includeSvgData: false).path;
    final bounds = path.getBounds().inflate(stroke.style.width / 2);
    scale = math.min(
      (size.width - 60) / math.max(1, bounds.width),
      (size.height - 50) / math.max(1, bounds.height),
    );
    origin = Offset(size.width / 2, size.height / 2) - bounds.center * scale;
    final metrics = path.computeMetrics().toList();
    Offset at(PathMetric metric, double fraction) =>
        origin +
        (metric.getTangentForOffset(metric.length * fraction)?.position ??
                bounds.center) *
            scale;
    curvePoint = metrics.isEmpty
        ? size.center(Offset.zero)
        : at(metrics.first, .35);
    tipPoint = metrics.isEmpty ? curvePoint : at(metrics.first, 1);
    headPoint = metrics.length < 2 ? tipPoint : at(metrics[1], 0);
  }
  final DrawingStroke stroke;
  final Size size;
  late final Path path;
  late final double scale;
  late final Offset origin, curvePoint, headPoint, tipPoint;
}

class _ShapePreview extends CustomPainter {
  _ShapePreview(this.geometry);
  final _PreviewGeometry geometry;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(geometry.origin.dx, geometry.origin.dy);
    canvas.scale(geometry.scale);
    canvas.drawPath(
      geometry.path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = geometry.stroke.style.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = Color(geometry.stroke.style.color),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ShapePreview old) => old.geometry != geometry;
}
