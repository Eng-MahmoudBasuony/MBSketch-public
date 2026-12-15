import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../domain/sessions/video_playback_cubit.dart';
import '../../domain/tracking_path.dart';
import '../../domain/video_tracking_target.dart';
import 'video_playback_repaint.dart';

/// Editor/review-only target bounds. Never saved in artwork or exported. Uses
/// the displayed image's exact sample and the same coordinate matrix as ink.
class VideoTrackingOutline extends StatefulWidget {
  const VideoTrackingOutline({
    super.key,
    required this.playback,
    required this.target,
  });
  final VideoPlaybackCubit playback;
  final VideoTrackingTarget target;
  @override
  State<VideoTrackingOutline> createState() => _VideoTrackingOutlineState();
}

class _VideoTrackingOutlineState extends State<VideoTrackingOutline> {
  late VideoPlaybackRepaint frames;
  @override
  void initState() {
    super.initState();
    frames = VideoPlaybackRepaint(widget.playback);
  }

  @override
  void didUpdateWidget(covariant VideoTrackingOutline old) {
    super.didUpdateWidget(old);
    if (!identical(widget.playback, old.playback)) {
      frames.dispose();
      frames = VideoPlaybackRepaint(widget.playback);
    }
  }

  @override
  void dispose() {
    frames.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: CustomPaint(
      painter: _TargetOutlinePainter(
        frames,
        widget.target,
        Theme.of(context).colorScheme.primary,
      ),
    ),
  );
}

class _TargetOutlinePainter extends CustomPainter {
  _TargetOutlinePainter(this.frames, this.target, Color color)
    : region = Rect.fromLTWH(
        target.region.x.toDouble(),
        target.region.y.toDouble(),
        target.region.width.toDouble(),
        target.region.height.toDouble(),
      ),
      viewport = Rect.fromLTWH(
        target.viewport.x.toDouble(),
        target.viewport.y.toDouble(),
        target.viewport.width.toDouble(),
        target.viewport.height.toDouble(),
      ),
      pen = (Paint()
        ..color = color
        ..style = PaintingStyle.stroke),
      super(repaint: frames);
  final VideoPlaybackRepaint frames;
  final VideoTrackingTarget target;
  final Rect region, viewport;
  final Paint pen;
  final matrix = Float64List(16);
  static const outlineWidth = 2.0;
  @override
  void paint(Canvas canvas, Size size) {
    final state = frames.playback.state;
    final source = state.source, frame = state.frame;
    if (source == null ||
        frame == null ||
        size.isEmpty ||
        target.identity.videoFingerprint != source.fingerprint) {
      return;
    }
    final sample = target.path?.sampleAtFrame(frame.presentationTime);
    if (sample?.status != TrackingStatus.valid) return;
    final scale = size.width / source.width;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(scale, size.height / source.height);
    canvas.clipRect(viewport);
    sample!.transform!.writeMatrix4(matrix);
    canvas.transform(matrix);
    pen.strokeWidth = outlineWidth / scale;
    canvas.drawRect(region, pen);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TargetOutlinePainter old) =>
      !identical(target, old.target) ||
      !identical(frames, old.frames) ||
      pen.color != old.pen.color;
}
