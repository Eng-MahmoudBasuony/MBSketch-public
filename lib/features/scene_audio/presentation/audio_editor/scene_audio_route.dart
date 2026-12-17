part of 'scene_audio_dialog.dart';

Future<void> showSceneAudioDialog(
  BuildContext context, {
  required EditorCubit editor,
  required WaveformRepository waveforms,
  required FilePickerMemory picker,
  required double sceneDuration,
  String? initialClipId,
  bool pickWhenEmpty = false,
}) async {
  final cubit = SceneAudioCubit(editor, waveforms);
  try {
    await showDialog<void>(
      context: context,
      builder: (_) => _SceneAudioDialog(
        cubit: cubit,
        picker: picker,
        sceneDuration: sceneDuration,
        initialClipId: initialClipId,
        pickWhenEmpty: pickWhenEmpty,
      ),
    );
  } finally {
    await cubit.close();
  }
}
