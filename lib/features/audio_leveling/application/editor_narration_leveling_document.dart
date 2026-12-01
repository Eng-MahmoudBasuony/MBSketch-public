import '../../editor/application/editor_cubit.dart';
import '../../../core/document/domain/project.dart';
import '../domain/audio_leveling.dart';
import 'narration_leveling_document.dart';

class EditorNarrationLevelingDocument implements NarrationLevelingDocument {
  EditorNarrationLevelingDocument(this.editor)
    : source = editor.state.project,
      epoch = editor.documentEpoch,
      revision = editor.state.revision,
      entries = projectNarration(editor.state.project);
  final EditorCubit editor;
  final DoodleProject source;
  final int epoch, revision;
  @override
  final List<NarrationEntry> entries;
  @override
  bool get isCurrent =>
      !editor.isClosed &&
      identical(editor.state.project, source) &&
      editor.documentEpoch == epoch &&
      editor.state.revision == revision;
  @override
  Stream<void> get changes => editor.stream.map((_) {});
  @override
  bool apply(List<PreparedAudioLevel> results) =>
      isCurrent &&
      editor.applyNarrationLeveling(
        source: source,
        epoch: epoch,
        revision: revision,
        results: results,
      );
}
