import '../studio_asset_catalog.dart';
import '../studio_document.dart';
import '../studio_document_edits.dart';

/// Commit one drawing at a time. A save can fill several matching elements,
/// so always reread the original scene before requesting the next drawing.
Future<void> completeSceneDrawings({
  required StudioScene scene,
  required bool Function() active,
  required StudioDocument Function() read,
  required StudioAssetCatalog catalog,
  required Future<StudioAsset?> Function(StudioElement) generate,
  required Future<void> Function(StudioDocument) save,
}) async {
  for (var index = 0; index < scene.elements.length; index++) {
    if (!active()) return;
    final document = read();
    final current = document.scenes.firstWhere((s) => s.id == scene.id);
    final element = current.elements[index];
    if (element.isText || document.assetFor(element) != null) continue;
    final asset =
        catalog.reusableDrawing(document, element) ?? await generate(element);
    if (asset == null || !active()) return;
    await save(read().sharingDrawing(element, asset));
  }
}
