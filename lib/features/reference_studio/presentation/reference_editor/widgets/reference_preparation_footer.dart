import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../domain/reference_scene_repair.dart';
import '../../../domain/sessions/reference_cubit.dart';

class ReferencePreparationFooter extends StatelessWidget {
  const ReferencePreparationFooter({
    super.key,
    required this.state,
    required this.cubit,
    required this.canvas,
    required this.advanced,
    required this.onToggleAdvanced,
  });
  final ReferenceState state;
  final ReferenceCubit cubit;
  final Size canvas;
  final bool advanced;
  final VoidCallback onToggleAdvanced;
  @override
  Widget build(BuildContext context) {
    final doc = state.document;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (doc.boards.any((b) => b.approved))
          AppButton.textIcon(
            onPressed: state.busy ? null : onToggleAdvanced,
            icon: Icon(advanced ? Icons.expand_less : Icons.tune),
            label: AppText(context.l10n.advancedAdjustments),
          ),
        if (advanced &&
            doc.boards.any((b) => b.approved && b.editableScene == null))
          AppButton.textIcon(
            onPressed: state.busy
                ? null
                : () async {
                    await cubit.repairApprovedArtwork();
                    if (!context.mounted || cubit.state.message.isNotEmpty) {
                      return;
                    }
                    final scenes = await cubit.prepareScenes(canvas);
                    if (scenes != null && context.mounted) {
                      Navigator.pop(context, [
                        for (final scene in scenes)
                          Scene.fromJson({
                            ...scene.toJson(),
                            referenceRepairKey: true,
                          }),
                      ]);
                    }
                  },
            icon: const Icon(Icons.auto_fix_high),
            label: AppText(context.l10n.repairUpdateApprovedArtwork),
          ),
        if (state.preparation case final progress?) ...[
          AppText(
            '${context.l10n.scene} ${progress.scene} / ${progress.total} — '
            '${(progress.stage == ReferencePreparationStage.separating ? context.l10n.separatingElements : context.l10n.convertingElementsSvg)}'
            '${progress.elements > 0 ? ' (${progress.element}/${progress.elements})' : ''}',
          ),
          AppButton.text(
            onPressed: cubit.cancelPreparation,
            child: AppText(context.l10n.stopPreparation),
          ),
        ] else
          AppText(
            context
                .l10n
                .technicalScenesAlreadyContainEditableElementsImageBoardsSeparatedConvertedAsNeeded,
          ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: AppButton.primaryIcon(
              onPressed: state.busy || !doc.boards.any((b) => b.approved)
                  ? null
                  : () async {
                      final scenes = await cubit.prepareScenes(
                        canvas,
                        separateElements: true,
                      );
                      if (scenes != null && context.mounted) {
                        Navigator.pop(context, scenes);
                      }
                    },
              icon: state.busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: AppProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.playlist_add_check),
              label: AppText(
                (state.busy
                    ? context.l10n.processing
                    : context.l10n.prepareAddApprovedScenes),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
