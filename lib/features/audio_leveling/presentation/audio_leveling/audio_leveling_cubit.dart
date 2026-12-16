import '../../../../core/document/domain/project.dart';
import '../../../../core/media/waveform_cubit.dart';
import '../../../editor/domain/document/editor_cubit.dart';
import '../../../editor/domain/document/editor_narration_leveling_document.dart';
import '../../domain/contracts/loudness_engine.dart';
import 'audio_leveling_draft_cubit.dart';

export 'audio_leveling_draft_cubit.dart'
    show AudioLevelingDraftCubit, AudioLevelingState;

/// Existing editor entry point retains its snapshot API and history policy.
class AudioLevelingCubit extends AudioLevelingDraftCubit {
  AudioLevelingCubit(
    EditorCubit editor,
    WaveformRepository waveforms,
    LoudnessEngine engine,
  ) : this._(
        editor,
        EditorNarrationLevelingDocument(editor),
        waveforms,
        engine,
      );

  AudioLevelingCubit._(
    this.editor,
    EditorNarrationLevelingDocument document,
    WaveformRepository waveforms,
    LoudnessEngine engine,
  ) : source = document.source,
      epoch = document.epoch,
      revision = document.revision,
      super(document, waveforms, engine);

  final EditorCubit editor;
  final DoodleProject source;
  final int epoch, revision;
}
