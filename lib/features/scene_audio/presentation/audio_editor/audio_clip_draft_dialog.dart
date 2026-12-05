import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';
import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/settings/settings_widgets.dart';
import '../../../design_system/presentation/typography/app_text.dart';
import '../../domain/audio_clip_draft.dart';
import 'audio_clip_draft_cubit.dart';
import 'widgets/audio_settings_content.dart';

Future<AudioClipEdit?> showAudioClipDraftDialog(
  BuildContext context,
  AudioClip source,
) => showDialog<AudioClipEdit>(
  context: context,
  builder: (_) => BlocProvider(
    create: (_) => AudioClipDraftCubit(source),
    child: const AudioClipDraftDialog(),
  ),
);

class AudioClipDraftDialog extends StatelessWidget {
  const AudioClipDraftDialog({super.key});
  @override
  Widget build(BuildContext context) =>
      BlocBuilder<AudioClipDraftCubit, AudioClipDraft>(
        builder: (context, draft) {
          final cubit = context.read<AudioClipDraftCubit>();
          void finish(AudioClipEditAction action) =>
              Navigator.pop(context, AudioClipEdit(action, draft));
          return SettingsDialog(
            title: AppText(context.l10n.backgroundMusicHeading),
            content: AudioSettingsContent(
              name: draft.original.name,
              start: draft.start,
              end: draft.end,
              volume: draft.volume,
              drawingOnly: draft.drawingOnly,
              onDrawingOnly: cubit.setDrawingOnly,
              onStart: cubit.setStart,
              onEnd: cubit.setEnd,
              onVolume: cubit.setVolume,
              onRemove: () => finish(AudioClipEditAction.remove),
            ),
            actions: [
              AppButton.text(
                onPressed: () => Navigator.pop(context),
                child: AppText(context.l10n.cancel),
              ),
              AppButton.primary(
                onPressed: draft.canApply
                    ? () => finish(AudioClipEditAction.apply)
                    : null,
                child: AppText(context.l10n.apply),
              ),
            ],
          );
        },
      );
}
