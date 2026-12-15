import '../../core/media/waveform_cubit.dart';
import '../../features/audio_leveling/data/loudness_engine.dart';
import '../../features/audio_leveling/domain/narration_leveling_document.dart';
import '../../features/audio_leveling/presentation/audio_leveling/audio_leveling_draft_cubit.dart';
import 'injection_container.dart';

export '../../features/audio_leveling/data/loudness_engine.dart'
    show supportsLoudnessLeveling;

Future<void> withAudioLeveling({
  required NarrationLevelingDocument document,
  required WaveformRepository waveforms,
  required Future<void> Function(AudioLevelingDraftCubit) show,
}) => DependencyScope.run((scope) async {
  final engine = LocalLoudnessEngine();
  scope.onClose(engine.close);
  final cubit = AudioLevelingDraftCubit(document, waveforms, engine);
  scope.onClose(cubit.close);
  await show(cubit);
});
