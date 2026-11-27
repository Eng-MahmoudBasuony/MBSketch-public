import 'video_document_persistence.dart';

/// Desktop composition owns the selected-file leases until pending saves and
/// readers finish. Selection cancellation never creates or replaces a file.
abstract interface class VideoDocumentAccess
    implements VideoDocumentPersistence {
  Future<String?> chooseDocument();
  Future<String?> chooseDestination(String suggestedName);
  Future<void> close();
}
