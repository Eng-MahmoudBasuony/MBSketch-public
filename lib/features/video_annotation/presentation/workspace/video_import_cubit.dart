import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/contracts/video_inspector.dart';
import '../../domain/video_source.dart';

enum VideoImportPhase { idle, inspecting, ready, failed }

class VideoImportState {
  const VideoImportState({
    this.phase = VideoImportPhase.idle,
    this.source,
    this.error,
  });
  final VideoImportPhase phase;
  final VideoSource? source;
  final Object? error;
}

/// Temporary import/relink preparation only. The document owner decides when
/// to commit a verified result. Failed/cancelled candidates retain the last
/// valid source, and source inspection never runs in playback/build callbacks.
class VideoImportCubit extends Cubit<VideoImportState> {
  VideoImportCubit(this.inspector) : super(const VideoImportState());
  final VideoInspector inspector;
  VideoInspection? _operation;
  int _generation = 0;

  Future<void> inspect(String path) async {
    final token = ++_generation;
    _operation?.cancel();
    _operation = null;
    emit(
      VideoImportState(
        phase: VideoImportPhase.inspecting,
        source: state.source,
      ),
    );
    try {
      final operation = inspector.inspect(path);
      _operation = operation;
      final source = await operation.result;
      if (isClosed || token != _generation) return;
      _operation = null;
      emit(VideoImportState(phase: VideoImportPhase.ready, source: source));
    } catch (error) {
      if (isClosed || token != _generation) return;
      _operation = null;
      emit(
        VideoImportState(
          phase: VideoImportPhase.failed,
          source: state.source,
          error: error,
        ),
      );
    }
  }

  void cancel() {
    ++_generation;
    _operation?.cancel();
    _operation = null;
    if (!isClosed) {
      emit(
        VideoImportState(
          phase: state.source == null
              ? VideoImportPhase.idle
              : VideoImportPhase.ready,
          source: state.source,
        ),
      );
    }
  }

  @override
  Future<void> close() {
    ++_generation;
    _operation?.cancel();
    _operation = null;
    return super.close();
  }
}
