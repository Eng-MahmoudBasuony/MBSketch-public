import 'package:flutter/widgets.dart';

import '../../core/media/application/waveform_cubit.dart';
import '../../core/media/audio_playback.dart';
import '../../core/platform/file_picker_memory.dart';
import '../editor/application/editor_cubit.dart';
import '../output_variants/application/output_scene_snapshot.dart';
import '../script_studio/data/studio_ai.dart';
import 'application/scene_sync_cubit.dart';
import 'data/scene_linker.dart';
import 'data/speech_engine.dart';
import 'data/sync_input_picker.dart';
import 'presentation/scene_sync/scene_sync_navigation.dart';

/// Creates and releases owned providers; the dialog borrows the ready session.
Future<void> showSceneSynchronization(
  BuildContext context, {
  required EditorCubit editor,
  required WaveformRepository waveforms,
  required FilePickerMemory picker,
}) async {
  final source = editor.state.project;
  final index = editor.state.sceneIndex;
  final ai = await createStudioAi();
  SpeechTimingEngine? speech;
  AudioPlayback? audio;
  SceneSyncCubit? draft;
  try {
    speech = createSpeechTimingEngine();
    audio = AudioPlayback();
    draft = SceneSyncCubit(
      editor: editor,
      speech: speech,
      linker: CodexSceneSpeechLinker(ai),
      waveforms: waveforms,
      snapshot: () =>
          OutputSceneSnapshot(editor.artworks).capture(source, index),
    );
    if (!context.mounted) return;
    await showSceneSyncDialog(
      context,
      cubit: draft,
      audio: audio,
      inputs: SyncInputPicker(picker),
    );
  } finally {
    try {
      await draft?.close();
    } finally {
      try {
        await audio?.dispose();
      } finally {
        try {
          await speech?.close();
        } finally {
          await ai.close();
        }
      }
    }
  }
}
