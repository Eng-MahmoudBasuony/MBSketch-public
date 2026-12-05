import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/rendering/renderer.dart';
import '../../../../../core/rendering/timeline.dart';
import '../../../../../l10n/app_strings.dart';
import '../camera_draft_cubit.dart';
import '../../../domain/camera_frame_geometry.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

/// Editor-only frame interaction. Preview paints through the existing scene renderer.
class CameraCanvas extends StatefulWidget {
  const CameraCanvas({
    super.key,
    required this.draft,
    required this.renderer,
    required this.clock,
    this.previewing = false,
  });
  final CameraDraftCubit draft;
  final DoodleRenderer renderer;
  final ValueNotifier<double> clock;
  final bool previewing;
  @override
  State<CameraCanvas> createState() => _CameraCanvasState();
}

class _CameraCanvasState extends State<CameraCanvas> {
  static const handleExtent = 24.0;
  static const handleVisualExtent = 16.0;
  static const canvasMargin = 16.0;
  static const canvasInset = Offset(canvasMargin, canvasMargin);
  Offset? dragOrigin;
  Rect? dragFrame;
  void beginDrag(DragStartDetails details, Rect rect) {
    dragOrigin = details.globalPosition;
    dragFrame = rect;
  }

  void endDrag() {
    dragOrigin = null;
    dragFrame = null;
  }

  CameraDraftCubit get draft => widget.draft;
  bool get previewing => widget.previewing;
  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<CameraDraftCubit, CameraDraftState>(
    bloc: draft,
    builder: (context, state) => LayoutBuilder(
      builder: (context, box) {
        final size = draft.settings.size;
        final scale = math
            .min(
              (box.maxWidth - canvasMargin * 2) / size.width,
              (box.maxHeight - canvasMargin * 2) / size.height,
            )
            .clamp(.01, 10.0);
        final display = size * scale;
        final m = state.move;
        final center = state.endFrame
            ? Offset(m.toX, m.toY)
            : Offset(m.fromX, m.fromY);
        final zoom = state.endFrame ? m.toZoom : m.fromZoom;
        final rect = Rect.fromCenter(
          center: center * scale + canvasInset,
          width: display.width / zoom,
          height: display.height / zoom,
        );
        final editable = !previewing && (state.focus == null || state.endFrame);
        final color = Theme.of(context).colorScheme.primary;
        final plan = draft.previewPlan();
        return Center(
          child: Listener(
            onPointerSignal: editable
                ? (event) {
                    if (event is PointerScrollEvent) {
                      GestureBinding.instance.pointerSignalResolver.register(
                        event,
                        (_) {
                          final next = CameraFrameGeometry.scrollZoom(
                            zoom,
                            event.scrollDelta.dy,
                          );
                          if (next.isFinite) draft.frame(center, next);
                        },
                      );
                    }
                  }
                : null,
            child: SizedBox.fromSize(
              size: display + const Offset(canvasMargin * 2, canvasMargin * 2),
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  Positioned(
                    left: canvasMargin,
                    top: canvasMargin,
                    width: display.width,
                    height: display.height,
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: _CameraPainter(
                          widget.renderer,
                          plan,
                          draft,
                          previewing,
                          widget.clock,
                        ),
                      ),
                    ),
                  ),
                  if (!previewing) ...[
                    Positioned.fromRect(
                      rect: rect,
                      child: GestureDetector(
                        key: const ValueKey('camera-edit-frame'),
                        behavior: HitTestBehavior.translucent,
                        dragStartBehavior: DragStartBehavior.down,
                        onPanStart: editable ? (d) => beginDrag(d, rect) : null,
                        onPanUpdate: editable
                            ? (d) {
                                if (dragFrame == null || dragOrigin == null) {
                                  return;
                                }
                                draft.frame(
                                  (dragFrame!.center +
                                          d.globalPosition -
                                          dragOrigin! -
                                          canvasInset) /
                                      scale,
                                  zoom,
                                );
                              }
                            : null,
                        onPanEnd: (_) => endDrag(),
                        onPanCancel: endDrag,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            border: Border.all(color: color, width: 2),
                            color: color.withValues(alpha: .04),
                          ),
                        ),
                      ),
                    ),
                    for (final (index, corner) in [
                      rect.topLeft,
                      rect.topRight,
                      rect.bottomLeft,
                      rect.bottomRight,
                    ].indexed)
                      Positioned(
                        left: corner.dx - handleExtent / 2,
                        top: corner.dy - handleExtent / 2,
                        child: GestureDetector(
                          key: ValueKey('camera-frame-corner-$index'),
                          behavior: HitTestBehavior.opaque,
                          dragStartBehavior: DragStartBehavior.down,
                          onPanStart: editable
                              ? (d) => beginDrag(d, rect)
                              : null,
                          onPanUpdate: editable
                              ? (d) {
                                  if (dragFrame == null || dragOrigin == null) {
                                    return;
                                  }
                                  final next = CameraFrameGeometry.resize(
                                    dragFrame!,
                                    CameraFrameCorner.values[index],
                                    d.globalPosition - dragOrigin!,
                                    display,
                                  );
                                  draft.frame(
                                    (next.center - canvasInset) / scale,
                                    display.width / next.width,
                                  );
                                }
                              : null,
                          onPanEnd: (_) => endDrag(),
                          onPanCancel: endDrag,
                          child: MouseRegion(
                            cursor: editable
                                ? (index == 0 || index == 3
                                      ? SystemMouseCursors.resizeUpLeftDownRight
                                      : SystemMouseCursors
                                            .resizeUpRightDownLeft)
                                : SystemMouseCursors.basic,
                            child: SizedBox(
                              width: handleExtent,
                              height: handleExtent,
                              child: Center(
                                child: Container(
                                  width: handleVisualExtent,
                                  height: handleVisualExtent,
                                  decoration: BoxDecoration(
                                    color: color,
                                    border: Border.all(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onPrimary,
                                    ),
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      left: rect.left.clamp(
                        0,
                        math.max(0, display.width - 120),
                      ),
                      top: (rect.top - 30).clamp(
                        0,
                        math.max(0, display.height - 30),
                      ),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: AppText(
                            (state.endFrame
                                ? context.l10n.endFrame
                                : context.l10n.startFrame),
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

class _CameraPainter extends CustomPainter {
  _CameraPainter(
    this.renderer,
    this.plan,
    this.draft,
    this.previewing,
    this.clock,
  ) : super(repaint: clock);
  final DoodleRenderer renderer;
  final ScenePlan plan;
  final CameraDraftCubit draft;
  final bool previewing;
  final ValueNotifier<double> clock;
  @override
  void paint(Canvas canvas, Size size) {
    final source = draft.settings.size;
    canvas.save();
    canvas.scale(size.width / source.width, size.height / source.height);
    canvas.clipRect(Offset.zero & source);
    renderer.paintScene(
      canvas,
      draft.settings,
      plan,
      previewing ? clock.value : 0,
      editing: !previewing,
      completedArtwork: previewing,
      showHand: false,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CameraPainter old) =>
      old.plan != plan ||
      old.previewing != previewing ||
      old.renderer != renderer;
}
