import 'dart:typed_data';

import '../../../editor/domain/document/editor_cubit.dart';
import '../image_import.dart';

/// Coordinates only a selected image's preparation and insertion. The UI
/// owns picking, error feedback and preview resources; dependencies are borrowed.
class ImageImportOperation {
  const ImageImportOperation(this.importer, this.editor);

  final ImageImport importer;
  final EditorCubit editor;

  Future<void> run(
    String name,
    Uint8List bytes, {
    required String projectId,
    required String sceneId,
    required bool Function() isOpen,
    required void Function() beforeAdd,
  }) async {
    // Keep the current board-size snapshot after picker/read completion, and
    // the existing ID-only validity policy after preparation. A stale result
    // does not cancel decoding or dispose shared cached artwork.
    final graphic = await importer.create(
      name,
      bytes,
      editor.state.project.settings.size,
    );
    if (!isOpen() ||
        editor.state.project.id != projectId ||
        editor.state.scene.id != sceneId) {
      return;
    }
    beforeAdd();
    editor.add(graphic);
  }
}
