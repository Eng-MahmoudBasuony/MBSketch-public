import 'dart:async';

import '../../../audio_leveling/application/narration_leveling_document.dart';
import '../../../audio_leveling/domain/audio_leveling.dart';
import 'video_audio_draft_cubit.dart';
import '../../application/video_narration_rules.dart';

export '../../application/video_narration_rules.dart';

/// Leveling borrows the outer audio draft. Applying here never commits document
/// history; the outer Apply includes all trim/gain/leveling edits in one Undo.
class VideoNarrationLevelingDocument implements NarrationLevelingDocument {
  VideoNarrationLevelingDocument(this.draft)
    : source = draft.state,
      entries = videoNarrationEntries(draft.original, draft.state.audio);
  final VideoAudioDraftCubit draft;
  final VideoAudioDraftState source;
  @override
  final List<NarrationEntry> entries;
  @override
  bool get isCurrent =>
      draft.isCurrent && identical(draft.state, source) && !source.busy;
  @override
  Stream<void> get changes => Stream.multi((controller) {
    final audio = draft.stream.listen((_) => controller.add(null));
    final document = draft.owner.stream.listen((_) => controller.add(null));
    controller.onCancel = () async {
      await Future.wait([audio.cancel(), document.cancel()]);
    };
  });
  @override
  bool apply(List<PreparedAudioLevel> results) {
    if (!isCurrent) return false;
    draft.levelAudio(source, results);
    // Acceptance is distinct from mutation, as in the existing editor owner:
    // a reviewed matched recording closes the dialog without creating history.
    return true;
  }
}
