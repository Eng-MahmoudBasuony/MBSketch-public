part of 'video_target_selection_cubit.dart';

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
