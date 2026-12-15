import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/media/export_cancellation.dart';
import '../../domain/contracts/video_mp4_encoder.dart';
import '../../domain/export/video_export_work.dart';
import '../../domain/video_annotation_document.dart';

enum VideoExportPhase {
  idle,
  rendering,
  saving,
  cancelling,
  succeeded,
  cancelled,
  failed,
}

class VideoExportState {
  const VideoExportState({
    this.phase = VideoExportPhase.idle,
    this.completed = 0,
    this.total = 0,
    this.path,
    this.error,
  });
  final VideoExportPhase phase;
  final int completed, total;
  final String? path;
  final Object? error;
  bool get busy =>
      phase == VideoExportPhase.rendering ||
      phase == VideoExportPhase.saving ||
      phase == VideoExportPhase.cancelling;
}

typedef VideoExportFactory = VideoExportWork Function(
  VideoAnnotationDocument document,
  void Function(int completed, int total) onProgress,
);

/// Owns one captured export and unpublished output, not document history or
/// borrowed platform services. Composition closes this owner before media/file
/// grants. Rendering progress is throttled away from preview frame callbacks.
class VideoExportCubit extends Cubit<VideoExportState> {
  VideoExportCubit({required this.createExport, required this.publisher})
    : super(const VideoExportState());
  final VideoExportFactory createExport;
  final VideoExportPublisher publisher;
  static const progressInterval = Duration(milliseconds: 100);
  Future<void>? _pending, _closing;
  VideoExportWork? _render;
  VideoExportPublication? _publication;
  bool _cancelled = false;

  Future<void> start(VideoAnnotationDocument snapshot, String suggestedName) {
    if (_closing != null || isClosed || _pending != null) {
      throw StateError('Video export is unavailable or already running.');
    }
    if (suggestedName.trim().isEmpty) throw ArgumentError('Empty export name.');
    _cancelled = false;
    emit(const VideoExportState(phase: VideoExportPhase.rendering));
    final job = _run(snapshot, suggestedName);
    _pending = job;
    return job.whenComplete(() => _pending = null);
  }

  void cancel() {
    if (!state.busy || _cancelled) return;
    _cancelled = true;
    emit(const VideoExportState(phase: VideoExportPhase.cancelling));
    _render?.cancel();
    _publication?.cancel();
  }

  Future<void> _run(VideoAnnotationDocument snapshot, String name) async {
    EncodedVideo? output;
    VideoExportState? outcome;
    final progress = Stopwatch()..start();
    try {
      final render = createExport(snapshot, (completed, total) {
        if (_cancelled ||
            isClosed ||
            state.phase != VideoExportPhase.rendering) {
          return;
        }
        if (completed < 0 || total <= 0 || completed > total) {
          throw ArgumentError('Invalid video export progress.');
        }
        if (completed != total && progress.elapsed < progressInterval) return;
        progress.reset();
        emit(
          VideoExportState(
            phase: VideoExportPhase.rendering,
            completed: completed,
            total: total,
          ),
        );
      });
      _render = render;
      output = await render.result;
      _render = null;
      if (_cancelled) throw ExportCancelled();
      emit(const VideoExportState(phase: VideoExportPhase.saving));
      final publication = publisher.publish(output, name);
      _publication = publication;
      final path = await publication.result;
      _publication = null;
      if (path != null && path.isEmpty) {
        throw const FormatException('Invalid exported video path.');
      }
      // A cancellation arriving after atomic publication cannot remove a saved
      // result or falsely report that no file was created.
      outcome = VideoExportState(
        phase: path == null
            ? VideoExportPhase.cancelled
            : VideoExportPhase.succeeded,
        path: path,
      );
    } on ExportCancelled {
      outcome = const VideoExportState(phase: VideoExportPhase.cancelled);
    } catch (error) {
      outcome = VideoExportState(
        phase: VideoExportPhase.failed,
        path: error is VideoExportPublicationFailure
            ? error.committedPath
            : null,
        error: error,
      );
    } finally {
      _render = null;
      _publication = null;
      try {
        await output?.close();
      } catch (error) {
        outcome = VideoExportState(
          phase: VideoExportPhase.failed,
          path: outcome?.path,
          error: error,
        );
      }
      if (!isClosed && outcome != null) emit(outcome);
    }
  }

  @override
  Future<void> close() =>
      _closing ??= _dispose().whenComplete(() => super.close());
  Future<void> _dispose() async {
    cancel();
    await _pending;
  }
}
