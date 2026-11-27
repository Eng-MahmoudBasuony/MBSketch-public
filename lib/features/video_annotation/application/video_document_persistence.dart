import '../domain/video_document_file.dart';

class SavedVideoDocument {
  const SavedVideoDocument(this.file, this.contentFingerprint);
  final VideoDocumentFile file;
  final String contentFingerprint;
}

/// Atomic storage boundary. Existing destinations require their previously
/// opened digest; failed writes must leave the prior file intact.
abstract interface class VideoDocumentPersistence {
  Future<SavedVideoDocument> read(String path);
  Future<String> save(
    String path,
    VideoDocumentFile file, {
    String? expectedFingerprint,
  });
}
