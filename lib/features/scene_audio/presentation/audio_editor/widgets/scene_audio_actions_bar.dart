import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../scene_audio_cubit.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';

class SceneAudioActionsBar extends StatelessWidget {
  const SceneAudioActionsBar({
    super.key,
    required this.state,
    required this.extendHold,
    required this.exceedsScene,
    required this.error,
    required this.onExtend,
    required this.onApply,
  });
  final SceneAudioState state;
  final bool extendHold;
  final bool exceedsScene;
  final String? error;
  final ValueChanged<bool?> onExtend;
  final VoidCallback onApply;
  @override
  Widget build(BuildContext context) {
    final error = this.error;
    return SizedBox(
      width: 640,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (exceedsScene || extendHold)
            CheckboxListTile(
              title: AppText(context.l10n.extendSceneHoldFitAudio),
              value: extendHold,
              onChanged: state.busy ? null : onExtend,
            ),
          if (error != null || (exceedsScene && !extendHold))
            SizedBox(
              width: 640,
              child: AppText(
                error == null
                    ? context.l10n.audioExceedsSceneExtendSceneHoldAdjustTiming
                    : context.localizeMessage(error),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          OverflowBar(
            alignment: MainAxisAlignment.end,
            spacing: 8,
            children: [
              AppButton.text(
                onPressed: () => Navigator.pop(context),
                child: AppText(context.l10n.cancel),
              ),
              AppButton.primary(
                onPressed: state.busy || state.error != null ? null : onApply,
                child: AppText(context.l10n.apply),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
