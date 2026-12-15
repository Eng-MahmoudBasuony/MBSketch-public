import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/media/export_cancellation.dart';
import '../../domain/contracts/video_portable_copy_access.dart';
import '../../domain/video_document_file.dart';
import '../../domain/video_package_name.dart';

enum VideoPortableCopyPhase {
  idle,
  copying,
  cancelling,
  succeeded,
  cancelled,
  failed,
}

class VideoPortableCopyState {
  const VideoPortableCopyState({
    this.phase = VideoPortableCopyPhase.idle,
    this.copied = 0,
    this.total = 0,
    this.path,
    this.error,
  });
  final VideoPortableCopyPhase phase;
  final int copied, total;
  final String? path;
  final Object? error;
  bool get busy =>
      phase == VideoPortableCopyPhase.copying ||
      phase == VideoPortableCopyPhase.cancelling;
}

/// One modal owns cancellation/progress for a captured copy. History, source
/// leases and desktop access remain borrowed and unchanged.
class VideoPortableCopyCubit extends Cubit<VideoPortableCopyState> {
  VideoPortableCopyCubit({required this.access, required this.snapshot})
    : super(const VideoPortableCopyState());
  final VideoPortableCopyAccess access;
  final VideoDocumentFile snapshot;
  ExportCancellation? _cancellation;
  Future<void>? _pending, _closing;

  Future<void> start(String name) {
    if (_closing != null || isClosed || _pending != null) {
      throw StateError('Portable copy unavailable.');
    }
    if (!VideoPackageName.valid(name)) {
      throw ArgumentError('Invalid package name.');
    }
    final cancellation = ExportCancellation();
    _cancellation = cancellation;
    emit(const VideoPortableCopyState(phase: VideoPortableCopyPhase.copying));
    // Install ownership before a synchronous platform/fake response completes.
    final job = Future<void>(() => _copy(name, cancellation));
    _pending = job;
    return job.whenComplete(() => _pending = null);
  }

  Future<void> _copy(String name, ExportCancellation cancellation) async {
    VideoPortableCopyState outcome;
    try {
      final path = await access.savePortableCopy(
        snapshot,
        name,
        cancellation: cancellation,
        onProgress: (copied, total) {
          if (_closing != null || cancellation.cancelled || isClosed) return;
          if (copied < 0 || total <= 0 || copied > total) {
            throw ArgumentError('Invalid portable progress.');
          }
          emit(
            VideoPortableCopyState(
              phase: VideoPortableCopyPhase.copying,
              copied: copied,
              total: total,
            ),
          );
        },
      );
      if (path != null && path.isEmpty) {
        throw const FormatException('Empty package path.');
      }
      // A committed copy wins over a cancellation that arrived after rename.
      outcome = VideoPortableCopyState(
        phase: path == null
            ? VideoPortableCopyPhase.cancelled
            : VideoPortableCopyPhase.succeeded,
        path: path,
      );
    } on ExportCancelled {
      outcome = const VideoPortableCopyState(
        phase: VideoPortableCopyPhase.cancelled,
      );
    } catch (error) {
      outcome = VideoPortableCopyState(
        phase: VideoPortableCopyPhase.failed,
        error: error,
      );
    }
    _cancellation = null;
    if (_closing == null && !isClosed) emit(outcome);
  }

  void cancel() {
    if (!state.busy || _cancellation?.cancelled == true) return;
    emit(
      VideoPortableCopyState(
        phase: VideoPortableCopyPhase.cancelling,
        copied: state.copied,
        total: state.total,
      ),
    );
    _cancellation?.cancel();
  }

  @override
  Future<void> close() =>
      _closing ??= _dispose().whenComplete(() => super.close());
  Future<void> _dispose() async {
    cancel();
    await _pending;
  }
}
