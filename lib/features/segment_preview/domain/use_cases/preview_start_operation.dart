import '../../../../core/media/audio_playback.dart';
import '../../../../core/rendering/timeline.dart';
import '../../../editor/domain/document/editor_cubit.dart';
import '../../../timeline_view/domain/sessions/playback_scope_cubit.dart';

/// Authorizes only preview startup after the existing audio pause boundary.
/// Presentation owns the clock/display and activation; dependencies are borrowed.
/// Invalidation rejects a late result, without cancelling a native pause.
class PreviewStartOperation {
  PreviewStartOperation(this._editor, this._scope, this._audio);
  final EditorCubit _editor;
  final PlaybackScopeCubit _scope;
  final AudioPlayback _audio;
  int _generation = 0;
  bool _closed = false;

  /// Capture before presentation stops its ticker/updates the playing display.
  PreviewStartRequest? begin({
    ProjectPlan? planOverride,
    bool Function()? isCurrent,
  }) {
    if (_closed || _editor.isClosed || _scope.isClosed || _editor.state.busy) {
      return null;
    }
    final plan = _editor.state.plan, scope = _scope.state;
    if (plan == null || !scope.playable) return null;
    return PreviewStartRequest._(
      this,
      planOverride ?? plan,
      plan,
      scope,
      ++_generation,
      isCurrent,
    );
  }

  void invalidate() => ++_generation;

  void close() {
    _closed = true;
    invalidate();
  }
}

/// Short-lived immutable context; no resources or playback state are owned here.
class PreviewStartRequest {
  PreviewStartRequest._(
    this._operation,
    this.plan,
    this._sourcePlan,
    this.scope,
    this._generation,
    this._additionalValidity,
  );
  final PreviewStartOperation _operation;
  final ProjectPlan plan, _sourcePlan;
  final PlaybackScopeState scope;
  final int _generation;
  final bool Function()? _additionalValidity;

  /// Wait only after presentation has stopped its clock. Audio errors propagate
  /// to the existing guarded UI path. Preserve plan identity/scope value policy.
  Future<void> pauseAudio() => _operation._audio.pause();

  /// Read after awaiting pauseAudio, using the original synchronous guard.
  bool get isCurrent =>
      !_operation._closed &&
      !_operation._editor.isClosed &&
      !_operation._scope.isClosed &&
      _generation == _operation._generation &&
      identical(_sourcePlan, _operation._editor.state.plan) &&
      scope == _operation._scope.state &&
      (_additionalValidity?.call() ?? true);
}
