import 'dart:async';

import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../editor/domain/document/editor_cubit.dart';

enum TextTargetStatus { valid, stale, conflict }

enum TextOperationStatus { applied, cancelled, stale, conflict }

class TextOperationResult {
  const TextOperationResult(this.status, [this.warnings = const []]);
  final TextOperationStatus status;
  final List<String> warnings;
}

/// A single text dialog's context, captured before it opens. A document revision
/// is deliberately not used: selection and unrelated edits remain legitimate.
class TextOperationTarget {
  TextOperationTarget(this.editor, this.original, this.isOpen)
    : _projectId = editor.state.project.id,
      _sceneId = editor.state.scene.id {
    _subscription = editor.stream.listen((state) {
      if (!_matches(state)) _leftContext = true;
    });
  }

  final EditorCubit editor;
  final Graphic? original;
  final bool Function() isOpen;
  final String _projectId, _sceneId;
  late final StreamSubscription<EditorState> _subscription;
  bool _leftContext = false;
  bool _disposed = false;

  bool _matches(EditorState state) =>
      state.project.id == _projectId && state.scene.id == _sceneId;

  TextTargetStatus get status {
    if (_disposed ||
        !isOpen() ||
        editor.isClosed ||
        _leftContext ||
        !_matches(editor.state)) {
      return TextTargetStatus.stale;
    }
    final previous = original;
    if (previous != null) {
      final current = editor.state.scene.graphics.where(
        (g) => g.id == previous.id,
      );
      if (current.length != 1 ||
          !_sameValue(current.single.toJson(), previous.toJson())) {
        return TextTargetStatus.conflict;
      }
    }
    return TextTargetStatus.valid;
  }

  Future<void> dispose() async {
    _disposed = true;
    await _subscription.cancel();
  }
}

// Compare persisted element values, including fonts/runs and preserved legacy
// fields. Equivalent reloads and an edit undone back to these values are valid.
bool _sameValue(Object? a, Object? b) {
  if (identical(a, b)) return true;
  if (a is Map && b is Map) {
    return a.length == b.length &&
        a.keys.every((key) => b.containsKey(key) && _sameValue(a[key], b[key]));
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!_sameValue(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}

/// Coordinates only text creation and edits. Presentation owns the dialog,
/// input state and messages. The existing shared ArtworkStore owns compilation
/// and cached native pictures; discarding a result does not cancel compilation.
class TextOperation {
  const TextOperation(this.artworks, this.editor);
  final ArtworkStore artworks;
  final EditorCubit editor;

  Future<TextOperationResult> run(
    Graphic? graphic,
    TextOperationTarget target,
  ) async {
    if (graphic == null) {
      return const TextOperationResult(TextOperationStatus.cancelled);
    }
    var status = target.status;
    if (status != TextTargetStatus.valid) {
      return TextOperationResult(
        status == TextTargetStatus.conflict
            ? TextOperationStatus.conflict
            : TextOperationStatus.stale,
      );
    }
    if (target.original != null && target.original!.id != graphic.id) {
      return const TextOperationResult(TextOperationStatus.conflict);
    }
    final artwork = await artworks.load(graphic);
    status = target.status;
    if (status != TextTargetStatus.valid) {
      return TextOperationResult(
        status == TextTargetStatus.conflict
            ? TextOperationStatus.conflict
            : TextOperationStatus.stale,
      );
    }
    if (target.original == null) {
      editor.add(graphic);
    } else {
      editor.updateGraphic(graphic);
    }
    return TextOperationResult(
      TextOperationStatus.applied,
      List.unmodifiable(artwork.warnings),
    );
  }
}
