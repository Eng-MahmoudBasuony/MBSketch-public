import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/contracts/video_document_persistence.dart';
import '../../domain/sessions/video_document_cubit.dart';
import '../../domain/video_annotation_document.dart';
import '../../domain/video_document_file.dart';

class VideoSaveState {
  const VideoSaveState({
    required this.dirty,
    this.saving = false,
    this.path,
    this.error,
  });
  final bool dirty, saving;
  final String? path;
  final Object? error;
}

/// Owns a save session, never document history or its borrowed store. A write
/// captures an immutable snapshot; edits made during it remain unsaved.
class VideoSaveCubit extends Cubit<VideoSaveState> {
  VideoSaveCubit({
    required VideoDocumentCubit document,
    required this.persistence,
    required VideoDocumentFile file,
    String? openedPath,
    String? openedFingerprint,
  }) : _document = document,
       _file = file,
       _fingerprint = openedFingerprint,
       _saved = openedPath == null ? null : file.document,
       super(
         VideoSaveState(
           dirty:
               openedPath == null ||
               !file.document.sameContents(document.state.document),
           path: openedPath,
         ),
       ) {
    if (file.document.id != document.state.document.id ||
        !file.document.source.sameContent(document.state.document.source) ||
        (openedPath == null) != (openedFingerprint == null) ||
        (openedPath?.trim().isEmpty ?? false) ||
        (openedFingerprint?.isEmpty ?? false)) {
      throw ArgumentError('Invalid save session identity.');
    }
    _subscription = document.stream.listen((_) => _publish());
  }

  final VideoDocumentCubit _document;
  final VideoDocumentPersistence persistence;
  final VideoDocumentFile _file;
  late final StreamSubscription<VideoDocumentState> _subscription;
  VideoAnnotationDocument? _saved;
  String? _fingerprint;
  Future<bool>? _pending;
  bool _closing = false;
  Future<void>? _closingFuture;

  bool get hasUnsavedChanges =>
      _saved == null || !_saved!.sameContents(_document.state.document);

  /// Captures extensions and the current immutable document for independent
  /// copies. A copy never changes the primary save path or its dirty baseline.
  VideoDocumentFile capture() => _file.withDocument(_document.state.document);

  Future<bool> save(String path) {
    if (path.trim().isEmpty) throw ArgumentError('Empty save destination.');
    if (_closing || isClosed || _pending != null) return Future.value(false);
    final snapshot = _document.state.document;
    final expected = path == state.path ? _fingerprint : null;
    emit(
      VideoSaveState(dirty: hasUnsavedChanges, saving: true, path: state.path),
    );
    // Defer execution until _pending is installed, even for a synchronous fake
    // or a store that fails before its first await.
    final job = Future<bool>(() => _write(path, snapshot, expected));
    _pending = job;
    return job;
  }

  Future<bool> _write(
    String path,
    VideoAnnotationDocument snapshot,
    String? expected,
  ) async {
    try {
      final fingerprint = await persistence.save(
        path,
        _file.withDocument(snapshot),
        expectedFingerprint: expected,
      );
      _saved = snapshot;
      _fingerprint = fingerprint;
      if (!_closing) {
        emit(VideoSaveState(dirty: hasUnsavedChanges, path: path));
      }
      return true;
    } catch (error) {
      if (!_closing) {
        emit(
          VideoSaveState(
            dirty: hasUnsavedChanges,
            path: state.path,
            error: error,
          ),
        );
      }
      return false;
    } finally {
      _pending = null;
    }
  }

  void _publish() {
    if (_closing || isClosed) return;
    final dirty = hasUnsavedChanges;
    if (dirty == state.dirty) return;
    emit(
      VideoSaveState(
        dirty: dirty,
        saving: state.saving,
        path: state.path,
        error: state.error,
      ),
    );
  }

  @override
  Future<void> close() =>
      _closingFuture ??= _close().whenComplete(() => super.close());

  Future<void> _close() async {
    _closing = true;
    await _subscription.cancel();
    // Atomic file replacement cannot be revoked once dispatched. Keep the
    // owner's grants alive until this completes; never emit into a closed UI.
    await _pending;
  }
}
