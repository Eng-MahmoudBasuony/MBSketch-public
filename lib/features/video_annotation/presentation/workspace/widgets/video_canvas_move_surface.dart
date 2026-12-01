import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/rendering/graphic_transform.dart';
import '../../../../drawing/application/drawing_cubit.dart';
import '../../../../drawing/domain/drawing_stroke.dart';
import '../../../application/video_canvas_move_cubit.dart';
import '../../../application/video_selection_cubit.dart';
import '../../../application/video_ink_cubit.dart';
import '../../../application/video_playback_cubit.dart';
import '../../../application/video_workspace_session.dart';
import '../../widgets/video_ink_viewport.dart';

/// Editor-only pointer layer. Native texture and borrowed pictures keep their
/// identity; source geometry is independent of display scale and device DPI.
class VideoCanvasMoveSurface extends StatefulWidget {
  const VideoCanvasMoveSurface({super.key, required this.session});
  final VideoWorkspaceSession session;
  @override
  State<VideoCanvasMoveSurface> createState() => _VideoCanvasMoveSurfaceState();
}

class _VideoCanvasMoveSurfaceState extends State<VideoCanvasMoveSurface> {
  int? _pointer;
  Offset sourcePoint(Offset local, double width) {
    final source = widget.session.document.state.document.source;
    return local * (source.width / width);
  }

  @override
  Widget build(BuildContext context) =>
      BlocListener<DrawingCubit, DrawingState>(
        bloc: widget.session.drawing,
        listenWhen: (before, after) =>
            before.tool != after.tool || before.pickerOpen != after.pickerOpen,
        listener: (_, _) {
          _pointer = null;
          widget.session.moving.cancel();
        },
        child: LayoutBuilder(
          builder: (context, constraints) =>
              BlocBuilder<VideoCanvasMoveCubit, VideoCanvasMoveState>(
                bloc: widget.session.moving,
                builder: (context, move) => Listener(
                  behavior: HitTestBehavior.translucent,
                  onPointerDown: (event) {
                    final tool = widget.session.drawing.state;
                    if (_pointer != null ||
                        move.awaitingPreparation ||
                        tool.tool != DrawingTool.select ||
                        tool.pickerOpen ||
                        event.buttons != 1) {
                      return;
                    }
                    if (widget.session.moving.begin(
                      sourcePoint(event.localPosition, constraints.maxWidth),
                    )) {
                      _pointer = event.pointer;
                      widget.session.selection.select(
                        widget.session.moving.state.ink!.annotation.id,
                      );
                    } else {
                      widget.session.selection.select(null);
                    }
                  },
                  onPointerMove: (event) {
                    if (event.pointer == _pointer) {
                      widget.session.moving.move(
                        sourcePoint(event.localPosition, constraints.maxWidth),
                      );
                    }
                  },
                  onPointerUp: (event) {
                    if (event.pointer == _pointer) {
                      _pointer = null;
                      widget.session.moving.finish();
                    }
                  },
                  onPointerCancel: (event) {
                    if (event.pointer == _pointer) {
                      _pointer = null;
                      widget.session.moving.cancel();
                    }
                  },
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      VideoInkViewport(
                        playback: widget.session.media.playback,
                        ink: widget.session.ink,
                        renderer: widget.session.renderer,
                        previewPlan: move.plan,
                        annotationOffsets: move.ink == null
                            ? const {}
                            : {move.ink!.annotation.id: move.offset},
                      ),
                      if (move.ink == null)
                        _SelectedOutline(session: widget.session),
                      if (move.ink != null && move.plan != null)
                        IgnorePointer(
                          child: CustomPaint(
                            painter: _MoveOutline(
                              move,
                              widget.session,
                              Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
        ),
      );
}

/// Selection changes rebuild only this editor overlay. Native clock frames keep
/// their existing repaint path; selection is hidden while playback advances.
class _SelectedOutline extends StatelessWidget {
  const _SelectedOutline({required this.session});
  final VideoWorkspaceSession session;
  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: BlocBuilder<VideoSelectionCubit, String?>(
      bloc: session.selection,
      builder: (context, selected) => BlocBuilder<VideoInkCubit, VideoInkState>(
        bloc: session.ink,
        builder: (context, ink) =>
            BlocSelector<VideoPlaybackCubit, VideoPlaybackState, bool>(
              bloc: session.media.playback,
              selector: (state) => state.phase == VideoPlaybackPhase.paused,
              builder: (context, paused) {
                final plan = ink.plan;
                final clock = session.media.playback.state.frame?.clockTime;
                if (!paused ||
                    plan == null ||
                    ink.preparing ||
                    clock == null ||
                    !identical(
                      plan.document,
                      session.document.state.document,
                    )) {
                  return const SizedBox.shrink();
                }
                final items = plan.ink.where(
                  (item) => item.annotation.id == selected,
                );
                if (items.isEmpty) return const SizedBox.shrink();
                final item = items.single;
                final seconds =
                    clock.inMicroseconds / Duration.microsecondsPerSecond;
                if (!item.annotation.timing.visibleAt(clock) ||
                    (item.plan.exit != null &&
                        seconds >= item.plan.exit!.start)) {
                  return const SizedBox.shrink();
                }
                return CustomPaint(
                  painter: _MoveOutline(
                    VideoCanvasMoveState(ink: item, plan: plan),
                    session,
                    Theme.of(context).colorScheme.primary,
                  ),
                );
              },
            ),
      ),
    ),
  );
}

class _MoveOutline extends CustomPainter {
  _MoveOutline(this.move, this.session, this.color);
  final VideoCanvasMoveState move;
  final VideoWorkspaceSession session;
  final Color color;
  // Logical display pixels, independent of source resolution and track zoom.
  static const outlineWidth = 1.5;
  @override
  void paint(Canvas canvas, Size size) {
    final item = move.ink!, source = move.plan!.document.source;
    final frame = session.media.playback.state.frame;
    if (frame == null) return;
    final transform = item.transformAtFrame(
      frame.presentationTime,
      source.fingerprint,
    );
    if (transform == null) return;
    final fit = size.width / source.width;
    final points = graphicCorners(item.annotation.graphic)
        .map((point) {
          final mapped = transform.map(
            point.dx + move.offset.dx,
            point.dy + move.offset.dy,
          );
          return Offset(mapped.x, mapped.y) * fit;
        })
        .toList(growable: false);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final viewport = item.target?.viewport;
    if (viewport != null) {
      canvas.clipRect(
        Rect.fromLTWH(
          viewport.x * fit,
          viewport.y * fit,
          viewport.width * fit,
          viewport.height * fit,
        ),
      );
    }
    canvas.drawPath(
      Path()..addPolygon(points, true),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = outlineWidth,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MoveOutline old) =>
      !identical(move, old.move) || color != old.color;
}
