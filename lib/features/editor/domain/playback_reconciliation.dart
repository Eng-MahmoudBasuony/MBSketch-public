import 'package:flutter/foundation.dart';

import '../../drawing/domain/sessions/drawing_cubit.dart';
import '../../timeline_view/domain/sessions/playback_scope_cubit.dart';
import 'document/editor_cubit.dart';

/// Reconciles editor emissions with playback intent and transient move-only input.
/// Scope/drawing and preview state are borrowed; presentation owns the listener,
/// stop implementation, clock, audio and resources.
class PlaybackReconciliation {
  PlaybackReconciliation(
    EditorState initial,
    this._scope,
    this._drawing,
    this._stop,
  ) : _lastSelection = initial.selection,
      _lastSceneId = initial.scene.id,
      _lastProjectId = initial.project.id {
    _scope.reconcile(initial.plan, _lastSceneId, _lastSelection);
  }

  final PlaybackScopeCubit _scope;
  final DrawingCubit _drawing;
  final void Function({required bool resetTime}) _stop;
  Set<String> _lastSelection;
  String _lastSceneId, _lastProjectId;

  /// Called only for editor emissions, never by the high-frequency clock/build.
  /// Preview/revision are read live by the caller; no duplicate playback state.
  void reconcile(
    EditorState state, {
    required bool preview,
    required int? rangeRevision,
  }) {
    final selectionChanged = !setEquals(_lastSelection, state.selection);
    if (preview &&
        (state.revision != rangeRevision ||
            _lastSceneId != state.scene.id ||
            _lastProjectId != state.project.id ||
            (_scope.state.mode == PlaybackScope.selection &&
                selectionChanged))) {
      _stop(resetTime: _lastProjectId != state.project.id);
    }
    if (_lastSceneId != state.scene.id &&
        _scope.state.mode == PlaybackScope.scene) {
      _scope.choose(PlaybackScope.scene, state.scene.id, state.selection);
    }
    if (selectionChanged && _scope.state.mode == PlaybackScope.selection) {
      _scope.choose(PlaybackScope.selection, state.scene.id, state.selection);
    }
    _scope.reconcile(state.plan, state.scene.id, state.selection);
    if (selectionChanged ||
        _lastSceneId != state.scene.id ||
        _lastProjectId != state.project.id) {
      _drawing.cancelMoveOnly();
    }
    _lastSelection = state.selection;
    _lastSceneId = state.scene.id;
    _lastProjectId = state.project.id;
  }
}
