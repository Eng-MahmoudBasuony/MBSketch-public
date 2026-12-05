import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../director_cubit.dart';

class DirectorProjectAudioDialog extends StatelessWidget {
  const DirectorProjectAudioDialog({super.key, required this.director});
  final DirectorCubit director;
  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<DirectorCubit, DirectorState>(
    bloc: director,
    builder: (context, state) => AppDialog.alert(
      title: AppText(context.l10n.useProjectAudio),
      content: SizedBox(
        width: directorAudioPickerWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppText(
              context
                  .l10n
                  .chooseNarrationScenesTimelineOrderRegularCreationKeepsExistingTimingDirectAudio,
            ),
            const SizedBox(height: 12),
            if (state.audioChoices.isEmpty)
              AppText(
                context.l10n.noAudibleNarrationFoundProjectAddAudioSceneFirst,
              ),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    for (final source in state.audioChoices)
                      CheckboxListTile(
                        key: ValueKey(
                          'director-audio-scene-${source.scene.id}',
                        ),
                        value: state.selectedAudioSceneIds.contains(
                          source.scene.id,
                        ),
                        title: AppText(source.scene.name),
                        subtitle: AppText(
                          '${context.l10n.seconds('${source.start.toStringAsFixed(1)}–${(source.start + source.duration).toStringAsFixed(1)}')}\n${source.clips.map((c) => c.clip.name).join(' • ')}',
                        ),
                        onChanged: (value) => director.selectProjectAudio(
                          source.scene.id,
                          value == true,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        AppButton.text(
          onPressed: () => Navigator.of(context).pop(false),
          child: AppText(context.l10n.cancel),
        ),
        AppButton.primary(
          key: const ValueKey('director-use-selected-audio'),
          onPressed: state.selectedAudioSceneIds.isEmpty
              ? null
              : () => Navigator.of(context).pop(true),
          child: AppText(context.l10n.useSelectedAudio),
        ),
      ],
    ),
  );
}

const directorAudioPickerWidth = 520.0;
