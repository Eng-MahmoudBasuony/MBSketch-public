import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../editor/domain/document/editor_cubit.dart';
import '../../../library/domain/sessions/library_cubit.dart';

/// One SVG import's target, captured before the UI opens the picker.
/// Ordinary edits keep the target valid; leaving it invalidates this request,
/// even if the user subsequently returns. This does not cancel compilation.
class SvgImportTarget {
  SvgImportTarget(EditorCubit editor, this.isOpen)
    : _editor = editor,
      _projectId = editor.state.project.id,
      _sceneId = editor.state.scene.id {
    _subscription = editor.stream.listen((state) {
      if (!_matches(state)) _leftTarget = true;
    });
  }

  final EditorCubit _editor;
  final bool Function() isOpen;
  final String _projectId, _sceneId;
  late final StreamSubscription<EditorState> _subscription;
  bool _leftTarget = false;
  bool _disposed = false;

  bool get open => !_disposed && isOpen() && !_editor.isClosed;
  bool _matches(EditorState state) =>
      state.project.id == _projectId && state.scene.id == _sceneId;
  bool get canAddToScene => open && !_leftTarget && _matches(_editor.state);

  Future<void> dispose() async {
    _disposed = true;
    await _subscription.cancel();
  }
}

/// Coordinates only the existing single-file SVG import. The UI retains picker,
/// guarded error handling and warning presentation. Shared ArtworkStore owns
/// cached pictures, including concurrent requests for identical SVG content.
class SvgImport {
  const SvgImport(this.artworks, this.library, this.editor);
  final ArtworkStore artworks;
  final LibraryCubit library;
  final EditorCubit editor;

  Future<List<String>?> run(
    String name,
    Uint8List bytes,
    SvgImportTarget target, {
    bool addToScene = true,
  }) async {
    if (!target.open || library.isClosed) return null;
    final graphic = Graphic(name: name, svg: utf8.decode(bytes));
    final artwork = await artworks.load(graphic);
    if (!target.open || library.isClosed) return null;
    final width = math.min(250.0, artwork.size.width);
    final added = graphic.copyWith(
      width: width,
      height: width * artwork.size.height / artwork.size.width,
    );
    // The library belongs to the window, not the active scene. A scene switch
    // does not discard a successfully selected SVG from the user's library.
    await library.addGraphic(added);
    if (!target.open || library.isClosed) return null;
    if (addToScene && target.canAddToScene) {
      editor.add(added.copyWith(id: newId()));
    }
    return List.unmodifiable(artwork.warnings);
  }
}
