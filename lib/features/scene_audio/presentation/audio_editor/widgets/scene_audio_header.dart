import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../scene_audio_cubit.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/feedback/app_progress_indicator.dart';

class SceneAudioHeader extends StatelessWidget {
  const SceneAudioHeader({
    super.key,
    required this.state,
    required this.onSequential,
    required this.add,
  });
  final SceneAudioState state;
  final ValueChanged<bool> onSequential;
  final VoidCallback add;
  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppText(
          context
              .l10n
              .addRecordingsReviewTheirOrderThenApplyOnceChangesRemainDraftUntil,
        ),
        AppText.caption(
          context.l10n.upClipsMbPerScene(
            maxSceneAudioClips,
            maxSceneAudioBytes ~/ (1024 * 1024),
          ),
        ),
        SwitchListTile.adaptive(
          title: AppText(context.l10n.arrangeClipsConsecutively),
          value: state.sequential,
          onChanged: state.busy ? null : onSequential,
        ),
        AppButton.textIcon(
          onPressed: state.busy ? null : add,
          icon: const Icon(Icons.add),
          label: AppText(context.l10n.addAudioClips),
        ),
        if (state.clips.isEmpty && !state.busy)
          AppText(context.l10n.chooseOneMoreRecordingsAddScene),
        if (state.busy) const AppLinearProgressIndicator(),
      ],
    );
  }
}
