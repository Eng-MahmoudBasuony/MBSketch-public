export 'audio_leveling_draft_cubit.dart'
    show AudioLevelingDraftCubit, AudioLevelingState;

import '../../editor/application/editor_cubit.dart';
import '../../../core/media/application/waveform_cubit.dart';
import '../../../core/document/domain/project.dart';
import '../data/loudness_engine.dart';
import 'audio_leveling_draft_cubit.dart';
import 'editor_narration_leveling_document.dart';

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
