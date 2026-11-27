import 'dart:ui';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../drawing/drawing_stroke.dart';
import '../domain/tracking_region.dart';
import '../domain/video_source.dart';

enum VideoSelectionArea { target, viewport }

enum VideoSelectionError { tooSmall, targetOutsideViewport }

class VideoTargetSelectionState {
  const VideoTargetSelectionState({
    required this.viewport,
    this.target,
    this.area = VideoSelectionArea.target,
    this.error,
  });
  final TrackingRegion? target;
  final TrackingRegion viewport;
  final VideoSelectionArea area;
  final VideoSelectionError? error;
}

/// Temporary geometry only. Shared DrawingSurface owns pointer sampling; this
/// controller validates a completed source-pixel rectangle, never each frame.
class VideoTargetSelectionCubit extends Cubit<VideoTargetSelectionState> {
  VideoTargetSelectionCubit(this.source)
    : super(
        VideoTargetSelectionState(
          viewport: TrackingRegion(0, 0, source.width, source.height),
        ),
      );
  final VideoSource source;

  void choose(VideoSelectionArea area) => emit(
    VideoTargetSelectionState(
      target: state.target,
      viewport: state.viewport,
      area: area,
    ),
  );

  void select(DrawingStroke stroke) {
    if (stroke.tool != DrawingTool.rectangle || stroke.points.length < 2) {
      throw ArgumentError('Target selection requires a rectangle gesture.');
    }
    final bounds = Rect.fromPoints(stroke.points.first, stroke.points.last);
    if (![
      bounds.left,
      bounds.top,
      bounds.right,
      bounds.bottom,
    ].every((v) => v.isFinite)) {
      throw ArgumentError('Selection coordinates must be finite.');
    }
    final left = bounds.left.clamp(0, source.width).floor();
    final top = bounds.top.clamp(0, source.height).floor();
    final right = bounds.right.clamp(0, source.width).ceil();
    final bottom = bounds.bottom.clamp(0, source.height).ceil();
    if (right - left < TrackingRegion.minimumExtent ||
        bottom - top < TrackingRegion.minimumExtent) {
      emit(
        VideoTargetSelectionState(
          target: state.target,
          viewport: state.viewport,
          area: state.area,
          error: VideoSelectionError.tooSmall,
        ),
      );
      return;
    }
    final selected = TrackingRegion(left, top, right - left, bottom - top);
    final target = state.area == VideoSelectionArea.target
        ? selected
        : state.target;
    final viewport = state.area == VideoSelectionArea.viewport
        ? selected
        : state.viewport;
    if (target != null &&
        (target.x < viewport.x ||
            target.y < viewport.y ||
            target.x + target.width > viewport.x + viewport.width ||
            target.y + target.height > viewport.y + viewport.height)) {
      emit(
        VideoTargetSelectionState(
          target: state.target,
          viewport: state.viewport,
          area: state.area,
          error: VideoSelectionError.targetOutsideViewport,
        ),
      );
      return;
    }
    emit(
      VideoTargetSelectionState(
        target: target,
        viewport: viewport,
        area: state.area,
      ),
    );
  }
}
