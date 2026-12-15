import 'package:flutter/foundation.dart';

import '../../../editor/domain/document/editor_cubit.dart';
import '../../../../core/document/domain/project.dart';

/// Cached read model for the inspector, never a second selection/document owner.
/// Playback/layout-only updates reuse the prepared selection and cue lookup.
class LayerInspectorProjection {
  List<Graphic> selected = const [];
  Graphic? graphic;
  String? startsAt, exitStart, exitEnd;
  List<Graphic>? _graphics;
  Set<String>? _selection;
  Object? _plan;
  int? _sceneIndex;
  String? _member;

  void prepare(EditorState state, String? memberId) {
    final selectionChanged =
        !identical(_graphics, state.scene.graphics) ||
        !setEquals(_selection, state.selection);
    final memberChanged = _member != memberId;
    final planChanged =
        !identical(_plan, state.plan) || _sceneIndex != state.sceneIndex;
    if (!selectionChanged && !memberChanged && !planChanged) return;
    if (selectionChanged) {
      _graphics = state.scene.graphics;
      _selection = Set.unmodifiable(state.selection);
      selected = List.unmodifiable(
        state.scene.graphics.where(
          (graphic) => state.selection.contains(graphic.id),
        ),
      );
    }
    _member = memberId;
    graphic = selected.length == 1
        ? selected.single
        : selected.where((graphic) => graphic.id == memberId).firstOrNull;
    _plan = state.plan;
    _sceneIndex = state.sceneIndex;
    startsAt = exitStart = exitEnd = null;
    final plan = state.plan;
    if (graphic == null ||
        plan == null ||
        state.sceneIndex >= plan.segments.length) {
      return;
    }
    final segment = plan.segments[state.sceneIndex];
    final cue = segment.plan.graphics
        .where((cue) => cue.graphic.id == graphic!.id)
        .firstOrNull;
    if (cue == null) return;
    final start = segment.contentStart + cue.start;
    startsAt =
        '${(start ~/ 60).toString().padLeft(2, '0')}:${(start % 60).toStringAsFixed(1).padLeft(4, '0')}';
    if (cue.exit case final exit?) {
      exitStart = (segment.contentStart + exit.start).toStringAsFixed(2);
      exitEnd = (segment.contentStart + exit.end).toStringAsFixed(2);
    }
  }
}
