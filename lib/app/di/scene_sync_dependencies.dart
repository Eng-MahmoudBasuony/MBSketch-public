import '../../core/media/audio_playback.dart';
import '../../core/media/waveform_cubit.dart';
import '../../core/platform/file_picker_memory.dart';
import '../../features/editor/domain/document/editor_cubit.dart';
import '../../features/output_variants/domain/use_cases/output_scene_snapshot.dart';
import '../../features/scene_sync/data/scene_linker.dart';
import '../../features/scene_sync/data/speech_engine.dart';
import '../../features/scene_sync/data/sync_input_picker.dart';
import '../../features/scene_sync/domain/sessions/scene_sync_cubit.dart';
import '../../features/script_studio/data/studio_ai.dart';
import 'injection_container.dart';

Future<void> withSceneSync({
  required EditorCubit editor,
  required WaveformRepository waveforms,
  required FilePickerMemory picker,
  required Future<void> Function(SceneSyncCubit, AudioPlayback, SyncInputPicker)
  show,
}) => DependencyScope.run((scope) async {
  final source = editor.state.project;
  final index = editor.state.sceneIndex;
  final ai = await createStudioAi();
  scope.onClose(ai.close);
  final speech = createSpeechTimingEngine();
  scope.onClose(speech.close);
  final audio = AudioPlayback();
  scope.onClose(audio.dispose);
  final draft = SceneSyncCubit(
    editor: editor,
    speech: speech,
    linker: CodexSceneSpeechLinker(ai),
    waveforms: waveforms,
    snapshot: () => OutputSceneSnapshot(editor.artworks).capture(source, index),
  );
  scope.onClose(draft.close);
  await show(draft, audio, SyncInputPicker(picker));
});
