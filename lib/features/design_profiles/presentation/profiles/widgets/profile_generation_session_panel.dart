import 'package:flutter/material.dart';

import '../../../../../l10n/app_strings.dart';
import '../../../domain/profile_generation_failure.dart';
import '../../../domain/profile_generation_snapshot.dart';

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
          Text(
            context.l10n.savedGenerationSession,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          Text(
            context.l10n.generationStageValue(
              context.localizeMessage(
                profileGenerationStageLabel(
                  session.failure?.stage ?? session.stage,
                ),
              ),
            ),
          ),
          Text(
            context.l10n.completedImagesReviewPlanningRequests(
              session.imagesCompleted,
              session.textRequests,
            ),
          ),
          if (session.failure != null)
            Text(context.localizeMessage(session.failure!.message)),
          if (session.failure?.code.isNotEmpty == true)
            SelectableText(context.l10n.diagnosticCode(session.failure!.code)),
          Wrap(
            spacing: 8,
            children: [
              FilledButton.icon(
                onPressed: onResume,
                icon: const Icon(Icons.play_arrow),
                label: Text(context.l10n.resumeSavedGeneration),
              ),
              TextButton(
                onPressed: onRestart,
                child: Text(context.l10n.startNewGeneration),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
