part of 'video_library_draft_cubit.dart';

class VideoLibraryDraftState {
  const VideoLibraryDraftState({
    this.graphic,
    this.artwork,
    this.bounds,
    this.preparing = false,
    this.stale = false,
    this.error,
  });
  final Graphic? graphic;
  final Artwork? artwork;
  final Rect? bounds;
  final bool preparing, stale;
  final Object? error;
  bool get canApply =>
      graphic != null &&
      bounds != null &&
      !preparing &&
      !stale &&
      error == null;
}
