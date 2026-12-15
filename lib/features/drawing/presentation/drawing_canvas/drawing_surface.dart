import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/sessions/drawing_cubit.dart';
import '../../domain/drawing_geometry.dart';
import '../../domain/drawing_stroke.dart';

/// Coordinates are local to the zoomed board, never to the desktop viewport.
class DrawingSurface extends StatefulWidget {
  const DrawingSurface({
    super.key,
    required this.cubit,
    required this.sceneId,
    required this.boardSize,
    required this.fit,
    required this.enabled,
    required this.onStroke,
    required this.child,
  });
  final DrawingCubit cubit;
  final String sceneId;
  final Size boardSize;
  final double fit;
  final bool enabled;
  final ValueChanged<DrawingStroke> onStroke;
  final Widget child;
  @override
  State<DrawingSurface> createState() => _DrawingSurfaceState();
}

class _DrawingSurfaceState extends State<DrawingSurface> {
  final focus = FocusNode();
  int? pointer;
  String? scene;
  Offset point(Offset local) => Offset(
    (local.dx / widget.fit).clamp(0, widget.boardSize.width),
    (local.dy / widget.fit).clamp(0, widget.boardSize.height),
  );
  @override
  void didUpdateWidget(DrawingSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    final layoutChanged =
        pointer != null &&
        (oldWidget.fit != widget.fit ||
            oldWidget.boardSize != widget.boardSize);
    if (!widget.enabled ||
        oldWidget.sceneId != widget.sceneId ||
        layoutChanged) {
      pointer = null;
      scene = null;
      final previousScene = oldWidget.sceneId;
      final previousDraft = oldWidget.cubit.state;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            identical(widget.cubit, oldWidget.cubit) &&
            identical(widget.cubit.state, previousDraft) &&
            previousDraft.sceneId == previousScene &&
            (!widget.enabled ||
                widget.sceneId != previousScene ||
                layoutChanged)) {
          widget.cubit.cancel();
        }
      });
    }
  }

  @override
  void dispose() {
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: widget.boardSize.width * widget.fit,
    height: widget.boardSize.height * widget.fit,
    child: Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (widget.enabled)
          Positioned.fill(
            child: Focus(
              focusNode: focus,
              onKeyEvent: (_, event) {
                if (event is KeyDownEvent &&
                    event.logicalKey == LogicalKeyboardKey.escape) {
                  pointer = null;
                  widget.cubit.choose(DrawingTool.select);
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: MouseRegion(
                cursor: SystemMouseCursors.precise,
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (event) {
                    if (pointer != null || event.buttons != 1) return;
                    focus.requestFocus();
                    pointer = event.pointer;
                    scene = widget.sceneId;
                    widget.cubit.begin(
                      point(event.localPosition),
                      widget.sceneId,
                    );
                  },
                  onPointerMove: (event) {
                    if (event.pointer == pointer && scene == widget.sceneId) {
                      widget.cubit.append(point(event.localPosition));
                    }
                  },
                  onPointerUp: (event) {
                    if (event.pointer != pointer) return;
                    pointer = null;
                    if (scene != widget.sceneId) {
                      widget.cubit.cancel();
                      return;
                    }
                    widget.cubit.append(
                      point(event.localPosition),
                      endpoint: true,
                    );
                    final stroke = widget.cubit.finish(widget.sceneId);
                    if (stroke != null) widget.onStroke(stroke);
                  },
                  onPointerCancel: (event) {
                    if (event.pointer == pointer) {
                      pointer = null;
                      widget.cubit.cancel();
                    }
                  },
                  child: RepaintBoundary(
                    child: BlocBuilder<DrawingCubit, DrawingState>(
                      bloc: widget.cubit,
                      builder: (_, state) => CustomPaint(
                        painter: _DraftPainter(
                          state.sceneId == widget.sceneId &&
                                  state.points.length > 1
                              ? DrawingStroke(
                                  tool: state.tool,
                                  style: state.style,
                                  points: state.points,
                                )
                              : null,
                          widget.fit,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _DraftPainter extends CustomPainter {
  _DraftPainter(this.stroke, this.fit);
  final DrawingStroke? stroke;
  final double fit;
  @override
  void paint(Canvas canvas, Size size) {
    final value = stroke;
    if (value == null) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(fit);
    canvas.drawPath(
      DrawingGeometry.fromStroke(value, includeSvgData: false).path,
      Paint()
        ..color = Color(value.style.color)
        ..style = PaintingStyle.stroke
        ..strokeWidth = value.style.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DraftPainter old) =>
      old.stroke != stroke || old.fit != fit;
}
