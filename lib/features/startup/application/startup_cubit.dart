import 'package:flutter_bloc/flutter_bloc.dart';

enum StartupStage { catalog, hands, library, recentProjects, recovery, editor }

enum StartupStatus { loading, failed, ready }

class StartupState {
  const StartupState({
    this.status = StartupStatus.loading,
    this.stage = StartupStage.catalog,
    this.error,
  });
  final StartupStatus status;
  final StartupStage stage;
  final String? error;
  bool get ready => status == StartupStatus.ready;
}

/// Borrows preparation work from the resource owner. Owns only attempt state
/// and completed phase checkpoints, never editor resources or document history.
class StartupCubit extends Cubit<StartupState> {
  StartupCubit(this.prepare) : super(const StartupState());
  final Future<void> Function(StartupStage stage) prepare;
  int _next = 0;
  bool _running = false;

  Future<void> start() async {
    if (isClosed || _running || state.ready) return;
    _running = true;
    try {
      while (_next < StartupStage.values.length && !isClosed) {
        final stage = StartupStage.values[_next];
        emit(StartupState(stage: stage));
        await prepare(stage);
        if (isClosed) return;
        _next++;
      }
      if (!isClosed) {
        emit(
          const StartupState(
            status: StartupStatus.ready,
            stage: StartupStage.editor,
          ),
        );
      }
    } catch (error) {
      if (!isClosed) {
        emit(
          StartupState(
            status: StartupStatus.failed,
            stage: StartupStage.values[_next],
            error: error.toString(),
          ),
        );
      }
    } finally {
      _running = false;
    }
  }
}
