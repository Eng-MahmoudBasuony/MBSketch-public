import 'package:flutter/widgets.dart';

import '../../../../app/di/scene_sync_dependencies.dart';
import '../../../../core/media/waveform_cubit.dart';
import '../../../../core/platform/file_picker_memory.dart';
import '../../../editor/domain/document/editor_cubit.dart';
import 'scene_sync_navigation.dart';

Future<void> showSceneSynchronization(
  BuildContext context, {
  required EditorCubit editor,
  required WaveformRepository waveforms,
  required FilePickerMemory picker,
}) => withSceneSync(
  editor: editor,
  waveforms: waveforms,
  picker: picker,
  show: (draft, audio, inputs) async {
    if (!context.mounted) return;
    await showSceneSyncDialog(
      context,
      cubit: draft,
      audio: audio,
      inputs: inputs,
    );
  },
);
