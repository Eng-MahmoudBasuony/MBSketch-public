part of '../scene_audio_dialog.dart';

class _SceneClipSettings extends StatelessWidget {
  const _SceneClipSettings({
    required this.clip,
    required this.state,
    required this.cubit,
    required this.edit,
    required this.remove,
  });
  final SceneAudioClip clip;
  final SceneAudioState state;
  final SceneAudioCubit cubit;
  final void Function(
    SceneAudioClip, {
    double? start,
    double? end,
    double? volume,
  })
  edit;
  final ValueChanged<SceneAudioClip> remove;
  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!state.sequential)
          NumericField(
            label: context.l10n.startSceneSeconds,
            value: clip.start,
            onChanged: (v) => cubit.adjustClip(clip, placement: v),
          ),
        AbsorbPointer(
          absorbing: state.busy,
          child: AudioSettingsContent(
            key: ValueKey(clip.id),
            scrollable: false,
            name: clip.clip.name,
            start: clip.clip.trimStart,
            end: clip.clip.trimEnd,
            volume: clip.clip.volume,
            onStart: (v) => edit(clip, start: v),
            onEnd: (v) => edit(clip, end: v),
            onVolume: (v) => edit(clip, volume: v),
            onRemove: () => remove(clip),
          ),
        ),
      ],
    );
  }
}
