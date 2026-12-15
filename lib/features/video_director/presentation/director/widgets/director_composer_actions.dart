import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../../script_studio/domain/sessions/studio_cubit.dart';
import '../../../domain/director_reference.dart';
import '../director_cubit.dart';

enum DirectorSubmission {
  message,
  automatic;

  bool canStart(DirectorState director, StudioState studio) =>
      !studio.busy &&
      studio.connection.signedIn &&
      (this == automatic ? director.canDirectAudio : director.canSubmit);
}

class DirectorComposerActions extends StatelessWidget {
  const DirectorComposerActions({
    super.key,
    required this.director,
    required this.state,
    required this.studioCubit,
    required this.attachImage,
    required this.attach,
    required this.projectAudio,
    required this.automatic,
    required this.send,
    this.pausing = false,
  });
  final DirectorCubit director;
  final DirectorState state;
  final StudioCubit studioCubit;
  final ValueChanged<DirectorImageRole> attachImage;
  final VoidCallback attach;
  final VoidCallback projectAudio;
  final VoidCallback automatic;
  final VoidCallback send;
  final bool pausing;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    children: [
      PopupMenuButton<DirectorImageRole>(
        key: const ValueKey('director-attach-image'),
        enabled: !pausing && state.canSubmit,
        tooltip: context.l10n.attachImage,
        onSelected: attachImage,
        itemBuilder: (_) => [
          for (final role in DirectorImageRole.values)
            PopupMenuItem(
              value: role,
              child: AppText(
                role == DirectorImageRole.target
                    ? context.l10n.attachTargetScreenshot
                    : context.l10n.attachStyleReference,
              ),
            ),
        ],
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.image_outlined),
              const SizedBox(width: 8),
              AppText(context.l10n.attachImage),
            ],
          ),
        ),
      ),
      AppButton.secondaryIcon(
        key: const ValueKey('director-audio'),
        onPressed: !pausing && state.canAttachAudio ? attach : null,
        icon: const Icon(Icons.attach_file),
        label: AppText(context.l10n.attachRecording),
      ),
      if (director.supportsProjectAudio)
        AppButton.secondaryIcon(
          key: const ValueKey('director-project-audio'),
          onPressed: !pausing && state.canAttachAudio ? projectAudio : null,
          icon: const Icon(Icons.audio_file_outlined),
          label: AppText(context.l10n.useProjectAudio),
        ),
      if (!state.speechReady)
        AppButton.secondary(
          onPressed: pausing || state.busy ? null : director.prepareSpeech,
          child: AppText(context.l10n.downloadSpeechModel574Mb),
        ),
      BlocBuilder<StudioCubit, StudioState>(
        bloc: studioCubit,
        builder: (_, studio) => Tooltip(
          message: context
              .l10n
              .saveOriginalBackupThenRebuildNarrationTimingReplaceOldDrawingsCamerasBetween,
          child: AppButton.secondaryIcon(
            key: const ValueKey('director-automatic'),
            onPressed:
                !pausing && DirectorSubmission.automatic.canStart(state, studio)
                ? automatic
                : null,
            icon: const Icon(Icons.auto_awesome),
            label: AppText(context.l10n.directAudio),
          ),
        ),
      ),
      BlocBuilder<StudioCubit, StudioState>(
        bloc: studioCubit,
        builder: (_, studio) => AppButton.primaryIcon(
          key: const ValueKey('director-send'),
          onPressed:
              !pausing && DirectorSubmission.message.canStart(state, studio)
              ? send
              : null,
          icon: const Icon(Icons.send),
          label: AppText(context.l10n.send),
        ),
      ),
    ],
  );
}
