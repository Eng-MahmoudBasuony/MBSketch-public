import 'dart:async';

import '../../../../app/lifecycle/native_command_scope_cubit.dart';
import '../../domain/sessions/video_document_cubit.dart';
import 'video_save_cubit.dart';
import 'video_workspace_files.dart';
import 'video_workspace_import_cubit.dart';

/// Projects document/file availability into the app's existing native menu.
/// Owns subscriptions and a borrowed scope registration, never document history
/// or source/file services. Callbacks read current owners at invocation time.
class VideoNativeCommands {
  VideoNativeCommands({
    required this.registration,
    required this.importer,
    required this.onClose,
    required this.busy,
    this.files,
    this.onExport,
    this.onSettings,
  }) {
    _imports = importer.stream.listen((_) => _attachDocument());
    _files = files?.stream.listen((_) => _attachSave());
    _attachDocument();
    _attachSave();
  }
  final NativeCommandRegistration registration;
  final VideoWorkspaceImportCubit importer;
  final VideoWorkspaceFiles? files;
  final void Function() onClose;
  final bool Function() busy;
  final void Function()? onExport, onSettings;
  late final StreamSubscription<VideoWorkspaceImportState> _imports;
  late final StreamSubscription<VideoWorkspaceFilesState>? _files;
  StreamSubscription<VideoDocumentState>? _documentChanges;
  StreamSubscription<VideoSaveState>? _saveChanges;
  VideoDocumentCubit? _document;
  VideoSaveCubit? _save;
  bool _closed = false;

  void _attachDocument() {
    if (_closed) return;
    final next = importer.state.phase == VideoWorkspaceImportPhase.ready
        ? importer.state.workspace?.document
        : null;
    if (!identical(_document, next)) {
      unawaited(_documentChanges?.cancel());
      _document = next;
      _documentChanges = next?.stream.listen((_) => refresh());
    }
    refresh();
  }

  void _attachSave() {
    if (_closed) return;
    final next = files?.state.save;
    if (!identical(_save, next)) {
      unawaited(_saveChanges?.cancel());
      _save = next;
      _saveChanges = next?.stream.listen((_) => refresh());
    }
    refresh();
  }

  void refresh() {
    if (_closed) return;
    final blocked =
        busy() ||
        (files?.state.choosing ?? false) ||
        (_save?.state.saving ?? false);
    final ready = _document != null && !blocked;
    final empty =
        _document == null &&
        !blocked &&
        (importer.state.phase == VideoWorkspaceImportPhase.idle ||
            importer.state.phase == VideoWorkspaceImportPhase.failed);
    registration.update({
      'Undo': ready && _document!.state.canUndo ? _undo : null,
      'Redo': ready && _document!.state.canRedo ? _redo : null,
      'Save Project': ready && _save != null ? _saveCurrent : null,
      'Save a New Copy': ready && _save != null ? _saveAs : null,
      'Open Project': empty && files != null ? _open : null,
      'Import video': empty ? _import : null,
      'Close Project': onClose,
      'Export': ready ? onExport : null,
      'Project Settings': ready ? onSettings : null,
    });
  }

  void _undo() {
    if (!_closed) _document?.undo();
  }

  void _redo() {
    if (!_closed) _document?.redo();
  }

  void _saveCurrent() {
    if (!_closed && files != null) unawaited(files!.save());
  }

  void _saveAs() {
    if (!_closed && files != null) {
      unawaited(files!.save(chooseNewDestination: true));
    }
  }

  void _open() {
    if (!_closed && files != null) unawaited(files!.open());
  }

  void _import() {
    if (_closed) return;
    if (files != null) {
      unawaited(files!.importVideo());
    } else {
      unawaited(importer.choose());
    }
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    registration.release();
    await Future.wait([
      _imports.cancel(),
      if (_files != null) _files.cancel(),
      if (_documentChanges != null) _documentChanges!.cancel(),
      if (_saveChanges != null) _saveChanges!.cancel(),
    ]);
  }
}
