import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../domain/profile_generation_failure.dart';
import '../../../domain/profile_generation_snapshot.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/typography/app_selectable_text.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

class ProfileGenerationSessionPanel extends StatelessWidget {
  const ProfileGenerationSessionPanel({
    super.key,
    required this.session,
    this.onResume,
    this.onRestart,
  });
  final ProfileGenerationSessionInfo session;
  final VoidCallback? onResume, onRestart;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText(
            context.l10n.savedGenerationSession,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          AppText(
            context.l10n.generationStageValue(
              context.localizeMessage(
                profileGenerationStageLabel(
                  session.failure?.stage ?? session.stage,
                ),
              ),
            ),
          ),
          AppText(
            context.l10n.completedImagesReviewPlanningRequests(
              session.imagesCompleted,
              session.textRequests,
            ),
          ),
          if (session.failure != null)
            AppText(context.localizeMessage(session.failure!.message)),
          if (session.failure?.code.isNotEmpty == true)
            AppSelectableText(
              context.l10n.diagnosticCode(session.failure!.code),
            ),
          Wrap(
            spacing: 8,
            children: [
              AppButton.primaryIcon(
                onPressed: onResume,
                icon: const Icon(Icons.play_arrow),
                label: AppText(context.l10n.resumeSavedGeneration),
              ),
              AppButton.text(
                onPressed: onRestart,
                child: AppText(context.l10n.startNewGeneration),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
