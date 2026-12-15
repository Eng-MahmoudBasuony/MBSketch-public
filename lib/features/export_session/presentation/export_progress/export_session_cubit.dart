import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/media/export/export_artifact.dart';
import '../../../../core/media/export/export_delivery_result.dart';
import '../../../../core/media/export_cancellation.dart';

export '../../../../core/media/export/export_delivery_result.dart';

enum ExportSessionPhase {
  idle,
  encoding,
  delivering,
  completed,
  cancelled,
  failed,
}

typedef ExportEncode = Future<ExportArtifact> Function(
  ExportCancellation cancellation,
  void Function(double) progress,
);
typedef ExportDeliver = Future<ExportDeliveryResult> Function(
  ExportArtifact artifact,
  ExportCancellation cancellation,
);

@immutable
class ExportSessionState {
  const ExportSessionState({
    this.phase = ExportSessionPhase.idle,
    this.progress = 0,
    this.cancelRequested = false,
    this.delivery,
    this.error,
    this.cleanupError,
  });
  final ExportSessionPhase phase;
  final double progress;
  final bool cancelRequested;
  final ExportDeliveryResult? delivery;
  final Object? error, cleanupError;
  bool get active =>
      phase == ExportSessionPhase.encoding ||
      phase == ExportSessionPhase.delivering;
  bool get succeeded => phase == ExportSessionPhase.completed;
  ExportSessionState copyWith({
    ExportSessionPhase? phase,
    double? progress,
    bool? cancelRequested,
    Object? cleanupError,
    bool clearCleanupError = false,
  }) => ExportSessionState(
    phase: phase ?? this.phase,
    progress: progress ?? this.progress,
    cancelRequested: cancelRequested ?? this.cancelRequested,
    delivery: delivery,
    error: error,
    cleanupError: clearCleanupError ? null : cleanupError ?? this.cleanupError,
  );
}

/// Owns one attempt and its temporary output. Encoding and delivery are narrow
/// injected boundaries; widgets display state and request start/cancel only.
class ExportSessionCubit extends Cubit<ExportSessionState> {
  ExportSessionCubit({required this.encode, required this.deliver})
    : super(const ExportSessionState());
  final ExportEncode encode;
  final ExportDeliver deliver;
  ExportCancellation? _cancellation;
  ExportArtifact? _artifact;
  Future<bool>? _running;
  Future<void>? _closingFuture;
  bool _closing = false;
  bool _cleanupWarningFromArtifact = false;
  int _generation = 0;
  final _progressClock = Stopwatch();

  Future<bool> run() {
    if (_closing || isClosed) return Future<bool>.value(false);
    return _running ??= _execute().whenComplete(() => _running = null);
  }

  void cancel() {
    _cancellation?.cancel();
    if (!isClosed && state.active && !state.cancelRequested) {
      emit(state.copyWith(cancelRequested: true));
    }
  }

  Future<void> _disposeOwnedArtifact() async {
    final artifact = _artifact;
    if (artifact == null) return;
    await artifact.dispose();
    if (identical(_artifact, artifact)) _artifact = null;
  }

  Future<bool> _execute() async {
    final generation = ++_generation;
    final cancellation = _cancellation = ExportCancellation();
    _progressClock.reset();
    _progressClock.start();
    emit(const ExportSessionState(phase: ExportSessionPhase.encoding));
    var phase = ExportSessionPhase.failed;
    ExportDeliveryResult? delivery;
    Object? error, cleanupError;
    _cleanupWarningFromArtifact = false;
    try {
      // A previous successful delivery may have encountered a transient cleanup
      // error. Retry cleanup before allocating another output directory.
      await _disposeOwnedArtifact();
      cancellation.check();
      _artifact = await encode(cancellation, (value) {
        if (_closing ||
            isClosed ||
            cancellation.cancelled ||
            generation != _generation ||
            state.phase != ExportSessionPhase.encoding ||
            !value.isFinite) {
          return;
        }
        final bounded = value.clamp(0.0, 1.0).toDouble();
        if (bounded > state.progress &&
            (bounded >= 1 || _progressClock.elapsedMilliseconds >= 100)) {
          emit(state.copyWith(progress: bounded));
          _progressClock.reset();
        }
      });
      cancellation.check();
      if (!isClosed) {
        emit(state.copyWith(phase: ExportSessionPhase.delivering, progress: 1));
      }
      // Delivery borrows the artifact until this Future completes. Never delete
      // a source while the native picker or copy still consumes it.
      delivery = await deliver(_artifact!, cancellation);
      cleanupError = delivery.cleanupError;
      phase = delivery.kind == ExportDeliveryKind.cancelled
          ? ExportSessionPhase.cancelled
          : ExportSessionPhase.completed;
      // The destination is committed once delivery succeeds. A cancellation
      // arriving after that point must not misreport a saved file as failed.
    } on ExportDeliveryFailure catch (failure) {
      error = failure.error;
      cleanupError = failure.cleanupError;
      phase = failure.error is ExportCancelled
          ? ExportSessionPhase.cancelled
          : ExportSessionPhase.failed;
    } on ExportCancelled catch (failure) {
      error = failure;
      phase = ExportSessionPhase.cancelled;
    } catch (failure) {
      error = failure;
      phase = ExportSessionPhase.failed;
    } finally {
      try {
        await _disposeOwnedArtifact();
      } catch (failure) {
        if (cleanupError == null) {
          cleanupError = failure;
          _cleanupWarningFromArtifact = true;
        }
      }
      _progressClock.stop();
    }
    if (!isClosed && generation == _generation) {
      emit(
        ExportSessionState(
          phase: phase,
          progress: phase == ExportSessionPhase.completed ? 1 : state.progress,
          cancelRequested: cancellation.cancelled,
          delivery: delivery,
          error: error,
          cleanupError: cleanupError,
        ),
      );
    }
    return phase == ExportSessionPhase.completed;
  }

  @override
  Future<void> close() =>
      _closingFuture ??= _close().whenComplete(() => super.close());

  Future<void> _close() async {
    _closing = true;
    cancel();
    try {
      await _running;
    } finally {
      try {
        await _disposeOwnedArtifact();
        if (_cleanupWarningFromArtifact && !isClosed) {
          // A successful retry resolved this source-owned cleanup warning.
          // Destination cleanup/preference warnings retain their own outcome.
          emit(
            state.copyWith(
              cleanupError: state.delivery?.cleanupError,
              clearCleanupError: state.delivery?.cleanupError == null,
            ),
          );
          _cleanupWarningFromArtifact = false;
        }
      } catch (failure) {
        // Keep a committed result/primary error intact while exposing a distinct
        // cleanup issue. Widget disposal must not create an unhandled Future.
        if (!isClosed &&
            (state.cleanupError == null || _cleanupWarningFromArtifact)) {
          _cleanupWarningFromArtifact = true;
          emit(
            ExportSessionState(
              phase: state.phase,
              progress: state.progress,
              cancelRequested: state.cancelRequested,
              delivery: state.delivery,
              error: state.error,
              cleanupError: failure,
            ),
          );
        }
      }
    }
  }
}
