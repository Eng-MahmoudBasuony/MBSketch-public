import '../domain/studio_document.dart';
export 'studio_repository_stub.dart'
    if (dart.library.io) 'studio_repository_io.dart';

abstract interface class StudioRepository {
  Future<List<StudioAsset>> assets();
  Future<void> approve(StudioAsset asset);
  Future<StudioDocument?> readDraft(String projectId);
  Future<void> saveDraft(String projectId, StudioDocument document);
  Future<void> showLibrary();
}
