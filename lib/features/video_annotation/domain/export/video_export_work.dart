import '../contracts/video_mp4_encoder.dart';

/// Rendering and selected-file publication have separate cancellation and
/// ownership boundaries. The controller owns jobs, borrowing their factories.
abstract interface class VideoExportWork {
  Future<EncodedVideo> get result;
  void cancel();
}

abstract interface class VideoExportPublication {
  /// Null means destination selection was cancelled. A path confirms atomic
  /// publication completed; a partially written file is never returned.
  Future<String?> get result;
  void cancel();
}

abstract interface class VideoExportPublisher {
  /// Borrows the encoded file until result completes, including cancellation.
  /// Implementations must stream large files under an owned selected-file grant.
  VideoExportPublication publish(EncodedVideo video, String suggestedName);
}

/// Publication can commit successfully before grant teardown fails. Retain the
/// saved path so presentation never falsely reports that no output was created.
class VideoExportPublicationFailure implements Exception {
  const VideoExportPublicationFailure(this.cause, {this.committedPath});
  final Object cause;
  final String? committedPath;
}
