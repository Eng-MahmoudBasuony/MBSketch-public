import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../application/video_ink_cubit.dart';
import '../../application/video_ink_plan.dart';
import '../../application/video_ink_renderer.dart';
import '../../application/video_playback.dart';
import '../../application/video_playback_cubit.dart';
import 'video_playback_repaint.dart';

/// Stable native texture and overlay. Clock packets invalidate only paint, not
/// widget layout or the inspector/timeline controls. The route owns both Cubits
/// and renderer; this widget owns only its repaint bridge subscription.
class VideoInkViewport extends StatefulWidget {
  const VideoInkViewport({
    super.key,
    required this.playback,
    required this.ink,
    required this.renderer,
    this.previewPlan,
    this.annotationOffsets = const {},
  });
  final VideoPlaybackCubit playback;
  final VideoInkCubit ink;
  final VideoInkRenderer renderer;
  final VideoInkPlan? previewPlan;
  final Map<String, Offset> annotationOffsets;
  @override
  State<VideoInkViewport> createState() => _VideoInkViewportState();
}

class _VideoInkViewportState extends State<VideoInkViewport> {
  late VideoPlaybackRepaint _frames;
  @override
  void initState() {
    super.initState();
    _frames = VideoPlaybackRepaint(widget.playback);
  }

  @override
  void didUpdateWidget(covariant VideoInkViewport oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.playback, oldWidget.playback)) {
      _frames.dispose();
      _frames = VideoPlaybackRepaint(widget.playback);
    }
  }

  @override
  void dispose() {
    _frames.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      BlocSelector<
        VideoPlaybackCubit,
        VideoPlaybackState,
        (VideoPlaybackSurface?, double)
      >(
        bloc: widget.playback,
        selector: (state) => (
          state.surface,
          state.source == null ? 1 : state.source!.width / state.source!.height,
        ),
        builder: (context, selected) => AspectRatio(
          aspectRatio: selected.$2,
          child: RepaintBoundary(
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (selected.$1 != null)
                  Texture(
                    key: ValueKey(selected.$1!.textureId),
                    textureId: selected.$1!.textureId,
                  ),
                BlocBuilder<VideoInkCubit, VideoInkState>(
                  bloc: widget.ink,
                  builder: (context, state) => CustomPaint(
                    painter: _VideoInkPainter(
                      widget.previewPlan ??
                          (state.preparing || state.error != null
                              ? null
                              : state.plan),
                      widget.renderer,
                      _frames,
                      widget.annotationOffsets,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _VideoInkPainter extends CustomPainter {
  _VideoInkPainter(this.plan, this.renderer, this.frames, this.offsets)
    : super(repaint: frames);
  final VideoInkPlan? plan;
  final VideoInkRenderer renderer;
  final VideoPlaybackRepaint frames;
  final Map<String, Offset> offsets;
  @override
  void paint(Canvas canvas, Size size) {
    final prepared = plan, frame = frames.playback.state.frame;
    if (prepared == null ||
        frame == null ||
        prepared.document.source != frames.playback.state.source) {
      return;
    }
    renderer.paint(
      canvas,
      size,
      prepared,
      displayedFrame: frame.presentationTime,
      clockTime: frame.clockTime,
      annotationOffsets: offsets,
    );
  }

  @override
  bool shouldRepaint(covariant _VideoInkPainter oldDelegate) =>
      !identical(plan, oldDelegate.plan) ||
      !identical(renderer, oldDelegate.renderer) ||
      !identical(frames, oldDelegate.frames) ||
      !identical(offsets, oldDelegate.offsets);
}
