part of '../scene_audio_dialog.dart';

class _SceneTrimDialog extends StatelessWidget {
  const _SceneTrimDialog({
    required this.cubit,
    required this.trim,
    required this.close,
  });
  final SceneAudioCubit cubit;
  final SceneAudioClip trim;
  final VoidCallback close;
  @override
  Widget build(BuildContext context) {
    return AppDialog.alert(
      title: AppText(context.l10n.editAudio),
      content: SizedBox(
        width: 640,
        height: MediaQuery.sizeOf(context).height * .65,
        child: AudioTrimEditor(
          key: ValueKey(trim.id),
          source: trim,
          waveforms: cubit.waveforms,
          onCancel: close,
          onSave: (audio) {
            cubit.edit(trim.id, audio, trim.start);
            close();
          },
        ),
      ),
    );
  }
}
