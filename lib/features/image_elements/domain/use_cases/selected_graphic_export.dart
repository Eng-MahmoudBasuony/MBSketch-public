import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../../core/rendering/graphic_file_export.dart';
import '../../../editor/domain/document/editor_cubit.dart';

enum SelectedGraphicExportResult {
  inProgress,
  noSelection,
  saved,
  cancelled,
  discarded,
  failed,
}

/// Exports captured original artwork without changing the document/history.
/// Native delivery is supplied by the composition owner, never a BuildContext.
class SelectedGraphicExportOperation {
  SelectedGraphicExportOperation(
    this.editor,
    this.artworks, {
    required this.save,
    this.prepare = selectedGraphicFiles,
  });
  final EditorCubit editor;
  final ArtworkStore artworks;
  final Future<Uri?> Function(GraphicFile) save;
  final Future<GraphicFile> Function(List<Graphic>, ArtworkStore) prepare;
  bool _running = false;
  bool get isRunning => _running;

  bool canExport(Iterable<Graphic> graphics) =>
      graphics.isNotEmpty && graphics.every(canSaveGraphicFile);

  Future<SelectedGraphicExportResult> run({
    required bool Function() isOpen,
  }) async {
    if (_running) return SelectedGraphicExportResult.inProgress;
    final selected = editor.state.scene.graphics
        .where((graphic) => editor.state.selection.contains(graphic.id))
        .toList();
    if (!canExport(selected)) return SelectedGraphicExportResult.noSelection;
    _running = true;
    try {
      final file = await prepare(selected, artworks);
      if (!isOpen()) return SelectedGraphicExportResult.discarded;
      final result = await save(file);
      if (!isOpen()) return SelectedGraphicExportResult.discarded;
      return result == null
          ? SelectedGraphicExportResult.cancelled
          : SelectedGraphicExportResult.saved;
    } catch (_) {
      return SelectedGraphicExportResult.failed;
    } finally {
      _running = false;
    }
  }
}
