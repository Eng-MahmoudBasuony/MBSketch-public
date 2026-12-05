import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../scene_audio/presentation/audio_editor/audio_trim_cubit.dart';
import '../../../../../core/document/domain/project.dart';
import '../../../../../core/media/audio_playback.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

/// Reuses trim audition's shared playback and lifecycle without editing audio.
class NarrationAuditionDialog extends StatefulWidget {
  const NarrationAuditionDialog({
    super.key,
    required this.source,
    required this.label,
  });
  final String label;
  final SceneAudioClip source;
  @override
  State<NarrationAuditionDialog> createState() => _NarrationAuditionState();
}

class _NarrationAuditionState extends State<NarrationAuditionDialog> {
  late final audio = AudioPlayback();
  late final cubit = AudioTrimCubit(widget.source, audio);
  @override
  void dispose() {
    cubit.close().whenComplete(audio.dispose);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<AudioTrimCubit, AudioTrimState>(
        bloc: cubit,
        builder: (context, state) => AppDialog.alert(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              AppText(context.localizeMessage(widget.label)),
              AppText.body(widget.source.clip.name),
            ],
          ),
          content: SizedBox(
            width: 600,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Slider(
                    min: state.start,
                    max: state.end,
                    value: state.position.clamp(state.start, state.end),
                    onChanged: state.busy ? null : cubit.seek,
                  ),
                ),
                AppIconButton(
                  tooltip: (state.playing
                      ? context.l10n.pause
                      : context.l10n.play),
                  onPressed: state.busy
                      ? null
                      : state.playing
                      ? cubit.pause
                      : cubit.play,
                  icon: Icon(state.playing ? Icons.pause : Icons.play_arrow),
                ),
                if (state.error != null)
                  AppText(context.localizeMessage(state.error!)),
              ],
            ),
          ),
          actions: [
            AppButton.text(
              onPressed: () => Navigator.pop(context),
              child: AppText(context.l10n.close),
            ),
          ],
        ),
      );
}
