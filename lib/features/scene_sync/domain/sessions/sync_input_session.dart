import '../../../../core/media/audio_file_reader.dart' show SceneAudioFile;
import '../sync_input_selection.dart';
import '../use_cases/read_sync_script.dart';
import 'scene_sync_state.dart';

/// A picker can outlive the document, the draft, or the entire dialog.
/// Only the selecting request may release its flag. A successful multi-file
/// import advances its expected revision once per clip appended.
final class SyncInputSession {
  SyncInputSession({
    required this.read,
    required this.emit,
    required this.current,
    required this.isOpen,
    required this.revisionOfDraft,
    required this.onScript,
    required this.onAudio,
  });
  final SceneSyncState Function() read;
  final void Function(SceneSyncState) emit;
  final bool Function() current, isOpen;
  final int Function() revisionOfDraft;
  final void Function(String) onScript;
  final Future<bool> Function(SceneAudioFile) onAudio;
  SceneSyncState get state => read();
  int _scriptSelection = 0, _audioSelection = 0;

  void invalidate() {
    _scriptSelection++;
    _audioSelection++;
  }

  Future<String?> importScript(SyncInputSelection selection) async {
    if (!current() || state.interactionsBlocked) return null;
    final token = ++_scriptSelection;
    final revision = revisionOfDraft();
    emit(state.copyWith(selectingScript: true, error: state.error));
    bool accepted() =>
        current() && token == _scriptSelection && revision == revisionOfDraft();
    try {
      final file = await selection.selectScript();
      if (!accepted() || file == null) return null;
      final text = await const ReadSyncScript()(file, isCurrent: accepted);
      if (!accepted() || text == null) return null;
      onScript(text);
      emit(state.copyWith(clearInputError: true, error: state.error));
      return text;
    } catch (_) {
      if (accepted()) {
        emit(
          state.copyWith(
            inputError: 'Could not read the script.',
            error: state.error,
          ),
        );
      }
      return null;
    } finally {
      if (isOpen() && token == _scriptSelection) {
        emit(state.copyWith(selectingScript: false, error: state.error));
      }
    }
  }

  Future<void> importAudio(SyncInputSelection selection) async {
    if (!current() || state.interactionsBlocked) return;
    final token = ++_audioSelection;
    emit(state.copyWith(selectingAudio: true, error: state.error));
    var draftRevision = revisionOfDraft();
    bool accepted() =>
        current() &&
        token == _audioSelection &&
        draftRevision == revisionOfDraft();
    try {
      final files = await selection.selectAudio();
      for (final file in files) {
        if (!accepted()) return;
        final size = await file.length();
        if (!accepted()) return;
        final appended = await onAudio(
          SceneAudioFile(file.name, file.read, size: size),
        );
        if (appended) draftRevision++;
      }
    } catch (_) {
      if (accepted()) {
        emit(
          state.copyWith(
            inputError: 'Unable to import audio.',
            error: state.error,
          ),
        );
      }
    } finally {
      if (isOpen() && token == _audioSelection) {
        emit(state.copyWith(selectingAudio: false, error: state.error));
      }
    }
  }
}
