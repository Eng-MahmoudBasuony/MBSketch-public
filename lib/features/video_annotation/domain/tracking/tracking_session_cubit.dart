import 'package:flutter_bloc/flutter_bloc.dart';

import '../contracts/tracking_engine.dart';
import '../tracking_path.dart';

enum TrackingAnalysisPhase { idle, analyzing, failed }

class TrackingSessionState {
  const TrackingSessionState({
    required this.identity,
    this.path,
    this.phase = TrackingAnalysisPhase.idle,
  });
  final TrackingIdentity identity;
  final TrackingPath? path;
  final TrackingAnalysisPhase phase;
}

/// Temporary tracking draft only. Applying it to document history belongs to
/// the document owner. This controller never disposes its borrowed engine.
class TrackingSessionCubit extends Cubit<TrackingSessionState> {
  TrackingSessionCubit(this._engine, {required TrackingIdentity identity})
    : super(TrackingSessionState(identity: identity));

  final TrackingEngine _engine;
  TrackingOperation? _operation;
  int _generation = 0;

  void replaceDraft(TrackingIdentity identity, {TrackingPath? path}) {
    if (path != null && path.identity != identity) {
      throw ArgumentError('Draft path belongs to a different target.');
    }
    _cancelOperation();
    emit(TrackingSessionState(identity: identity, path: path));
  }

  /// True only when this request produced the accepted current draft.
  Future<bool> analyze(Duration start, Duration end) async {
    final request = TrackingRequest(
      identity: state.identity,
      start: start,
      end: end,
    );
    _cancelOperation();
    final generation = _generation;
    final before = state;
    emit(
      TrackingSessionState(
        identity: before.identity,
        path: before.path,
        phase: TrackingAnalysisPhase.analyzing,
      ),
    );
    TrackingOperation? operation;
    try {
      operation = _engine.begin(request);
      _operation = operation;
      final result = await operation.result;
      if (!_isCurrent(generation)) return false;
      final base =
          before.path ?? TrackingPath(identity: before.identity, samples: []);
      final merged = base.replaceAnalysis(
        resultIdentity: result.identity,
        start: start,
        end: end,
        replacements: result.samples,
      );
      emit(TrackingSessionState(identity: before.identity, path: merged));
      return true;
    } catch (_) {
      // A superseded failure is also stale; it must not overwrite the new draft.
      if (_isCurrent(generation)) {
        emit(
          TrackingSessionState(
            identity: before.identity,
            path: before.path,
            phase: TrackingAnalysisPhase.failed,
          ),
        );
      }
      return false;
    } finally {
      if (identical(_operation, operation)) {
        _operation = null;
        operation?.cancel();
      }
    }
  }

  bool _isCurrent(int generation) => !isClosed && generation == _generation;

  void cancelAnalysis() {
    _cancelOperation();
    if (!isClosed) {
      emit(TrackingSessionState(identity: state.identity, path: state.path));
    }
  }

  void _cancelOperation() {
    _generation++;
    final operation = _operation;
    _operation = null;
    operation?.cancel();
  }

  @override
  Future<void> close() {
    _cancelOperation();
    return super.close();
  }
}
