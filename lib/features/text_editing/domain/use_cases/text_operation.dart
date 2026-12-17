import 'dart:async';
import 'dart:math' as math;

import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../../core/rendering/graphic_transform.dart';
import '../../../../core/rendering/letter_strokes.dart';
import '../../../../core/document/domain/code_text.dart';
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
    final creating = target.original == null;
    if (creating &&
        !graphic.sourceJson.containsKey(writingKey) &&
        !hasCodeTextLayout(graphic.sourceJson)) {
      final candidate = graphic.copyWith(
        sourceJson: {...graphic.sourceJson, writingKey: automaticGuide},
      );
      if (writingGuide(candidate) != null) graphic = candidate;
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
    final state = editor.state;
    final board = state.project.settings.size;
    if (creating) {
      editor.add(
        graphic.sourceJson[writingKey] == automaticGuide
            ? fitWritingSize(
                graphic,
                artwork,
                state.scene,
                board.height,
                newLineWidth: graphic.width == 100 && graphic.height == 100
                    ? board.width - graphic.x
                    : null,
              )
            : graphic,
      );
    } else {
      final previous = target.original!;
      final faceChanged =
          previous.font != graphic.font ||
          previous.fontData != graphic.fontData ||
          previous.fontVariants != graphic.fontVariants ||
          !_sameValue(
            previous.languageFonts.toJson(),
            graphic.languageFonts.toJson(),
          );
      editor.updateGraphic(
        faceChanged && previous.fontSize == graphic.fontSize
            ? fitWritingSize(graphic, artwork, state.scene, board.height)
            : graphic,
      );
    }
    return TextOperationResult(
      TextOperationStatus.applied,
      List.unmodifiable(artwork.warnings),
    );
  }
}

// ArtworkPlacement fits the finished line and nib into one box. Adjust the
// effective size on creation or a face change, keeping the nominal point size as
// a stable reference across successive switches and save/reopen.
Graphic fitWritingSize(
  Graphic g,
  Artwork art,
  Scene scene,
  double boardHeight, {
  double? newLineWidth,
}) {
  final letter = art.letterHeight;
  if (letter == null ||
      art.writing == null ||
      art.warnings.isNotEmpty ||
      g.rotation != 0 ||
      g.sourceJson['FlutterContentAlignment'] == 'center' ||
      g.height <= 0 ||
      g.width <= 0 ||
      g.fontSize <= 0) {
    return g;
  }
  final lines = '\n'.allMatches(g.text ?? '').length + 1;
  final target = (art.size.height * g.fontSize * .95 / letter).clamp(
    g.fontSize,
    g.fontSize * 2 * lines,
  );
  // The blank editor draft has no authored box. Give the measured line its
  // natural width instead of squeezing it into the placeholder square.
  if (newLineWidth != null) {
    final available = boardHeight - g.y;
    final height = math.min(
      target,
      math.min(available, newLineWidth * art.size.height / art.size.width),
    );
    if (!height.isFinite || height <= 0) return g;
    return g.copyWith(
      width: art.size.width * height / art.size.height,
      height: height,
    );
  }
  final gap = g.fontSize * .25;
  var limit = boardHeight - g.y;
  for (final other in scene.graphics) {
    if (other.id == g.id || !other.visible) continue;
    final rect = graphicBounds(other);
    if (rect.right <= g.x || rect.left >= g.rect.right || rect.bottom <= g.y) {
      continue;
    }
    limit = math.min(limit, rect.top - g.y - gap);
  }
  // Protect intentional overlaps and avoid moving the following line.
  if (limit < g.height) return g;

  final maxHeight = math.min(limit, art.size.height * g.width / art.size.width);
  final height = math.min(maxHeight, target);
  if (!height.isFinite || height <= 0 || (height - g.height).abs() < .01) {
    return g;
  }
  return g.copyWith(height: height);
}
