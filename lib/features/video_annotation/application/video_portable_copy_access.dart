import '../../../infrastructure/export_cancellation.dart';
import '../domain/video_document_file.dart';

/// Selected directory grants and streamed copy preparation are owned by desktop
/// file access. Consumers borrow this capability without disposing that owner.
abstract interface class VideoPortableCopyAccess {
  Future<String?> savePortableCopy(
    VideoDocumentFile snapshot,
    String folderName, {
    required ExportCancellation cancellation,
    required void Function(int copied, int total) onProgress,
  });
}
