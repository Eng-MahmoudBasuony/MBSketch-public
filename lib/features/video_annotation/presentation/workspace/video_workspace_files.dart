import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/contracts/video_document_access.dart';
import '../../domain/contracts/video_document_persistence.dart';
import '../../domain/video_document_file.dart';
import 'video_save_cubit.dart';
import 'video_workspace_import_cubit.dart';

class VideoWorkspaceFilesState {
  const VideoWorkspaceFilesState({
    this.save,
    this.choosing = false,
    this.needsSource = false,
    this.error,
  });
  final VideoSaveCubit? save;
  final bool choosing;
  final bool needsSource;
  final Object? error;
}

/// Owns document file access and save state; the importer/media remain borrowed.
/// Saves capture immutable document data; file leases are independent of source
/// video leases. Composition cancels both owners when leaving during an import.
class VideoWorkspaceFiles extends Cubit<VideoWorkspaceFilesState> {
  VideoWorkspaceFiles({required this.importer, required this.access})
    : super(const VideoWorkspaceFilesState()) {
    _subscription = importer.stream.listen((_) => _attach());
    _attach();
  }
  final VideoWorkspaceImportCubit importer;
  final VideoDocumentAccess access;
  late final StreamSubscription<VideoWorkspaceImportState> _subscription;
  Future<bool>? _pending;
  Future<void>? _closing;
  SavedVideoDocument? _opened;
  String? _openedPath;

  void _attach() {
    if (isClosed || _closing != null || state.save != null) return;
    final workspace = importer.state.workspace;
    if (importer.state.phase != VideoWorkspaceImportPhase.ready ||
        workspace == null) {
      return;
    }
    emit(
      VideoWorkspaceFilesState(
        save: VideoSaveCubit(
          document: workspace.document,
          persistence: access,
          openedPath: _openedPath,
          openedFingerprint: _opened?.contentFingerprint,
          file: VideoDocumentFile(
            _opened?.file.document ?? workspace.document.state.document,
            original: {
              ...?_opened?.file.original,
              'source': {
                if (_opened?.file.original['source'] case final Map previous)
                  ...previous,
                'bookmark': ?importer.sourceBookmark,
              },
            },
          ),
        ),
      ),
    );
  }

  Future<bool> open() => _openIntent(false);
  Future<bool> relinkMissingSource() => _openIntent(true);

  Future<bool> importVideo() {
    if (isClosed ||
        _closing != null ||
        _pending != null ||
        importer.state.workspace != null) {
      return Future.value(false);
    }
    final work = Future<bool>(_importVideo);
    _pending = work;
    return work;
  }

  Future<bool> _importVideo() async {
    try {
      emit(const VideoWorkspaceFilesState(choosing: true));
      _opened = null;
      _openedPath = null;
      await importer.choose();
      if (_closing != null) return false;
      _attach();
      return importer.state.phase == VideoWorkspaceImportPhase.ready;
    } finally {
      _pending = null;
      if (_closing == null && state.choosing) {
        emit(const VideoWorkspaceFilesState());
      }
    }
  }

  Future<bool> _openIntent(bool relink) {
    if (isClosed ||
        _closing != null ||
        _pending != null ||
        importer.state.workspace != null ||
        (relink && _opened == null)) {
      return Future.value(false);
    }
    final work = Future<bool>(() => _open(relink));
    _pending = work;
    return work;
  }

  Future<bool> _open(bool relink) async {
    try {
      emit(
        VideoWorkspaceFilesState(
          choosing: true,
          needsSource: state.needsSource,
        ),
      );
      if (!relink) {
        final path = await access.chooseDocument();
        if (_closing != null || path == null) return false;
        final opened = await access.read(path);
        if (_closing != null) return false;
        _opened = opened;
        _openedPath = path;
      }
      final opened = _opened!;
      final source = opened.file.original['source'];
      final bookmark = source is Map ? source['bookmark'] : null;
      await importer.openSaved(
        opened.file.document,
        bookmark: bookmark is String ? bookmark : null,
        chooseReplacement: relink,
      );
      if (_closing != null) return false;
      _attach();
      final ready = importer.state.phase == VideoWorkspaceImportPhase.ready;
      if (!ready) {
        emit(
          VideoWorkspaceFilesState(
            needsSource: true,
            error: importer.state.error,
          ),
        );
      }
      return ready;
    } catch (error) {
      if (_closing == null) {
        emit(
          VideoWorkspaceFilesState(needsSource: _opened != null, error: error),
        );
      }
      return false;
    } finally {
      _pending = null;
      if (_closing == null && state.choosing) {
        emit(VideoWorkspaceFilesState(needsSource: state.needsSource));
      }
    }
  }

  Future<bool> save({bool chooseNewDestination = false}) {
    if (isClosed ||
        _closing != null ||
        _pending != null ||
        state.save == null) {
      return Future.value(false);
    }
    final job = Future<bool>(() => _save(chooseNewDestination));
    _pending = job;
    return job;
  }

  Future<bool> _save(bool chooseNewDestination) async {
    final owner = state.save!;
    try {
      var path = chooseNewDestination ? null : owner.state.path;
      if (path == null) {
        emit(VideoWorkspaceFilesState(save: owner, choosing: true));
        // The native panel sanitizes platform-invalid characters. Retain the
        // user's title rather than introducing a second document name.
        path = await access.chooseDestination(
          '${importer.state.workspace!.document.state.document.title}.mbsketch-video',
        );
        if (_closing != null || path == null) return false;
        emit(VideoWorkspaceFilesState(save: owner));
      }
      return await owner.save(path);
    } catch (error) {
      if (_closing == null) {
        emit(VideoWorkspaceFilesState(save: owner, error: error));
      }
      return false;
    } finally {
      _pending = null;
      if (_closing == null && state.choosing) {
        emit(VideoWorkspaceFilesState(save: owner));
      }
    }
  }

  @override
  Future<void> close() =>
      _closing ??= _dispose().whenComplete(() => super.close());
  Future<void> _dispose() async {
    await _subscription.cancel();
    // A picker must be dismissed before waiting for its result. Once a save has
    // started, keep its grant live through encoding and atomic replacement.
    try {
      if (state.choosing) {
        await access.close();
      } else {
        try {
          await state.save?.close();
        } finally {
          await access.close();
        }
      }
    } finally {
      await _pending;
      await state.save?.close();
    }
  }
}
