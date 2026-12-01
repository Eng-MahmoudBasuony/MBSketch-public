part of 'video_timing_draft_cubit.dart';

class VideoTimingDraftState {
  const VideoTimingDraftState({required this.timing, required this.conflicts});
  final AnnotationTiming timing;
  final List<AnnotationTimingConflict> conflicts;
}
