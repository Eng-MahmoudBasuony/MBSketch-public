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
            context.tr('Saved generation session'),
            style: Theme.of(context).textTheme.titleSmall,
          ),
          Text(
            context.tr('Stage: {stage}', {
              'stage': context.tr(
                profileGenerationStageLabel(
                  session.failure?.stage ?? session.stage,
                ),
              ),
            }),
          ),
          Text(
            context.tr(
              'Completed images: {images}. Review and planning requests: {turns}.',
              {
                'images': session.imagesCompleted,
                'turns': session.textRequests,
              },
            ),
          ),
          if (session.failure != null)
            Text(context.tr(session.failure!.message)),
          if (session.failure?.code.isNotEmpty == true)
            SelectableText(
              context.tr('Diagnostic code: {code}', {
                'code': session.failure!.code,
              }),
            ),
          Wrap(
            spacing: 8,
            children: [
              FilledButton.icon(
                onPressed: onResume,
                icon: const Icon(Icons.play_arrow),
                label: Text(context.tr('Resume saved generation')),
              ),
              TextButton(
                onPressed: onRestart,
                child: Text(context.tr('Start a new generation')),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
