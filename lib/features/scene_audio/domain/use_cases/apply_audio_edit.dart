import '../../../../core/document/domain/project.dart';
import '../../../editor/domain/document/editor_cubit.dart';

/// Borrows the existing editor; owns no player, clock, resource or request state.
/// Dialog drafts and the choice of when to invoke this remain presentation-owned.
void applyAudioEdit(
  EditorCubit editor, {
  required AudioClip original,
  required String? result,
  required bool voice,
  required double start,
  required double end,
  required double volume,
  required bool drawingOnly,
}) {
  if (result == 'cancel' || result == null) return;
  if (result == 'apply' &&
      (start < 0 || end < 0 || (end > 0 && end <= start))) {
    throw const FormatException('Audio trim end must follow its start.');
  }
  final next = AudioClip(
    name: original.name,
    drawingOnly: drawingOnly,
    data: original.data,
    trimStart: start,
    trimEnd: end,
    volume: volume,
  );
  if (voice) {
    editor.replaceScene(
      editor.state.scene.copyWith(
        voiceover: next,
        clearVoice: result == 'remove',
      ),
    );
  } else {
    editor.change(
      editor.state.project.copyWith(
        music: next,
        clearMusic: result == 'remove',
      ),
    );
  }
}
