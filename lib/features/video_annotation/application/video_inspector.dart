import '../domain/video_source.dart';

abstract interface class VideoInspector {
  VideoInspection inspect(String path);
}

/// Owns the external process, output preparation and cancellation for one import.
/// Consumers borrow the inspector and cancel only their own operation.
abstract interface class VideoInspection {
  Future<VideoSource> get result;
  void cancel();
}
