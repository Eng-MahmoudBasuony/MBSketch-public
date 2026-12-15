import 'package:flutter/material.dart';

import '../../../../drawing/domain/sessions/drawing_cubit.dart';
import '../../../../drawing/domain/drawing_stroke.dart';
import '../../../../drawing/presentation/drawing_canvas/drawing_surface.dart';
import '../../target_selection/video_target_selection_cubit.dart';
import '../../../domain/tracking_region.dart';
import '../../../domain/video_source.dart';

/// Owns only the temporary rectangle gesture. The review owns validation,
/// correction history and eventual document commit.
class VideoTrackingCorrectionSurface extends StatefulWidget {
  const VideoTrackingCorrectionSurface({
    super.key,
    required this.source,
    required this.frame,
    required this.enabled,
    required this.onRegion,
    required this.child,
  });
  final VideoSource source;
  final Duration frame;
  final bool enabled;
  final ValueChanged<TrackingRegion> onRegion;
  final Widget child;
  @override
  State<VideoTrackingCorrectionSurface> createState() =>
      _VideoTrackingCorrectionSurfaceState();
}

class _VideoTrackingCorrectionSurfaceState
    extends State<VideoTrackingCorrectionSurface> {
  late final drawing = DrawingCubit()..choose(DrawingTool.rectangle);
  late final selection = VideoTargetSelectionCubit(widget.source);
  @override
  void dispose() {
    drawing.close();
    selection.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, constraints) => DrawingSurface(
      cubit: drawing,
      sceneId: '${widget.source.fingerprint}:${widget.frame.inMicroseconds}',
      boardSize: Size(
        widget.source.width.toDouble(),
        widget.source.height.toDouble(),
      ),
      fit: constraints.maxWidth / widget.source.width,
      enabled: widget.enabled,
      onStroke: (stroke) {
        if (!widget.enabled) return;
        selection.select(stroke);
        final region = selection.state.target;
        if (selection.state.error == null && region != null) {
          widget.onRegion(region);
        }
      },
      child: widget.child,
    ),
  );
}
