/// A route retains this grant while native readers/player/export use the file.
/// Bookmark data is opaque platform metadata, separate from media identity.
abstract interface class VideoFileGrant {
  String get path;
  String get bookmark;
  Future<void> close();
}

abstract interface class VideoMediaAccess {
  Future<VideoFileGrant?> chooseVideo();
  Future<VideoFileGrant> restore(String bookmark);
  Future<void> close();
}
