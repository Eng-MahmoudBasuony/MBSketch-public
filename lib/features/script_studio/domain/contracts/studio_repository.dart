import '../studio_document.dart';

abstract interface class StudioRepository {
  Future<List<StudioAsset>> assets();
  Future<void> approve(StudioAsset asset);
  Future<StudioDocument?> readDraft(String projectId);
  Future<void> saveDraft(String projectId, StudioDocument document);
  Future<void> showLibrary();
}
