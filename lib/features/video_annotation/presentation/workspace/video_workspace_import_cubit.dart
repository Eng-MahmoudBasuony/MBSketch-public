import 'dart:isolate';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path/path.dart' as paths;

import '../../../../core/document/domain/project_json_values.dart' show newId;
import '../../domain/contracts/video_inspector.dart';
import '../../domain/contracts/video_media_access.dart';
import '../../domain/video_annotation_document.dart';
import 'video_import_cubit.dart';
import 'video_workspace_session.dart';

enum VideoWorkspaceImportPhase {
  idle,
  choosing,
  inspecting,
  preparing,
  ready,
  failed,
}

class VideoWorkspaceImportState {
  const VideoWorkspaceImportState({
    this.phase = VideoWorkspaceImportPhase.idle,
    this.workspace,
    this.error,
    this.cleanupError,
  });
  final VideoWorkspaceImportPhase phase;
  final VideoWorkspaceSession? workspace;
  final Object? error, cleanupError;
}

/// Route composition owner. Access transfers here; inspection/factory services
/// are borrowed. File grants remain live until the native workspace is closed.
/// A ready document cannot be silently replaced by another import.
class VideoWorkspaceImportCubit extends Cubit<VideoWorkspaceImportState> {
  VideoWorkspaceImportCubit({
    required this.access,
    required VideoInspector inspector,
    required this.createWorkspace,
  }) : inspection = VideoImportCubit(inspector),
       super(const VideoWorkspaceImportState());
  final VideoMediaAccess access;
  final VideoImportCubit inspection;
  final VideoWorkspaceSession Function(VideoAnnotationDocument) createWorkspace;
  VideoFileGrant? _grant;
  VideoWorkspaceSession? _workspace;
  Future<void>? _job, _closing;
  int _generation = 0;
  String? get sourceBookmark => _grant?.bookmark;

  /// Reopening verifies the selected media before constructing the document
  /// owner; saved annotations and history never transiently enter a blank file.
  Future<void> openSaved(
    VideoAnnotationDocument document, {
    String? bookmark,
    bool chooseReplacement = false,
  }) {
    if (_closing != null || isClosed || _workspace != null || _job != null) {
      return Future.value();
    }
    final generation = ++_generation;
    final work = _choose(
      generation,
      saved: document,
      bookmark: bookmark,
      chooseReplacement: chooseReplacement,
    );
    _job = work;
    return work.whenComplete(() {
      if (identical(_job, work)) _job = null;
    });
  }

  Future<void> choose() {
    if (_closing != null || isClosed || _workspace != null || _job != null) {
      return Future.value();
    }
    final generation = ++_generation;
    final work = _choose(generation);
    _job = work;
    return work.whenComplete(() {
      if (identical(_job, work)) _job = null;
    });
  }

  bool _current(int generation) =>
      _closing == null && !isClosed && generation == _generation;

  Future<void> _choose(
    int generation, {
    VideoAnnotationDocument? saved,
    String? bookmark,
    bool chooseReplacement = false,
  }) async {
    emit(
      const VideoWorkspaceImportState(
        phase: VideoWorkspaceImportPhase.choosing,
      ),
    );
    try {
      final grant = saved == null || chooseReplacement
          ? await access.chooseVideo()
          : await access.restore(
              bookmark ?? (throw StateError('Source bookmark is missing.')),
            );
      if (!_current(generation)) {
        await grant?.close();
        return;
      }
      if (grant == null) {
        emit(const VideoWorkspaceImportState());
        return;
      }
      _grant = grant;
      emit(
        const VideoWorkspaceImportState(
          phase: VideoWorkspaceImportPhase.inspecting,
        ),
      );
      await inspection.inspect(grant.path);
      if (!_current(generation)) return;
      if (inspection.state.phase != VideoImportPhase.ready ||
          inspection.state.source == null) {
        throw inspection.state.error ?? StateError('Video inspection failed.');
      }
      emit(
        const VideoWorkspaceImportState(
          phase: VideoWorkspaceImportPhase.preparing,
        ),
      );
      final verifiedSource = inspection.state.source!;
      if (verifiedSource.path != grant.path) {
        throw StateError('Inspection addressed another file.');
      }
      if (saved != null) {
        final savedSource = saved.source;
        if (!await Isolate.run(() => savedSource.sameContent(verifiedSource))) {
          throw StateError('Selected video is not the saved source.');
        }
      }
      final document = saved == null
          ? VideoAnnotationDocument(
              id: newId(),
              title: paths.basenameWithoutExtension(grant.path),
              source: verifiedSource,
            )
          : verifiedSource.path == saved.source.path
          ? saved
          : await Isolate.run(() => saved.copyWith(source: verifiedSource));
      if (!_current(generation)) return;
      final workspace = createWorkspace(document);
      _workspace = workspace;
      await workspace.ready;
      if (!_current(generation)) return;
      if (workspace.media.state.error != null ||
          workspace.ink.state.error != null) {
        throw workspace.media.state.error ?? workspace.ink.state.error!;
      }
      emit(
        VideoWorkspaceImportState(
          phase: VideoWorkspaceImportPhase.ready,
          workspace: workspace,
        ),
      );
    } catch (error) {
      if (!_current(generation)) return;
      // Keep grant ownership until the failed native candidate has relinquished
      // its readers. Close/retry never revokes a live player's security scope.
      Object? cleanupError;
      try {
        await _workspace?.close();
        _workspace = null;
      } catch (failure) {
        cleanupError = failure;
      }
      if (_workspace == null) {
        try {
          await _grant?.close();
          _grant = null;
        } catch (failure) {
          cleanupError ??= failure;
        }
      }
      if (_current(generation)) {
        emit(
          VideoWorkspaceImportState(
            phase: VideoWorkspaceImportPhase.failed,
            error: error,
            cleanupError: cleanupError,
          ),
        );
      }
    }
  }

  @override
  Future<void> close() =>
      _closing ??= _dispose().whenComplete(() => super.close());
  Future<void> _dispose() async {
    ++_generation;
    Object? failure;
    StackTrace? failureStack;
    Future<void> release(Future<void> Function() dispose) async {
      try {
        await dispose();
      } catch (error, stack) {
        failure ??= error;
        failureStack ??= stack;
      }
    }

    await release(inspection.close);
    if (_workspace != null) await release(_workspace!.close);
    // Also cancels an open native picker and rejects late grant acquisition.
    await release(access.close);
    if (_job != null) await release(() => _job!);
    if (_grant != null) await release(_grant!.close);
    _grant = null;
    _workspace = null;
    if (failure != null) Error.throwWithStackTrace(failure!, failureStack!);
  }
}
