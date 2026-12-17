part of '../home_page.dart';

class RecoveryBanner extends StatelessWidget {
  const RecoveryBanner({
    super.key,
    required this.project,
    required this.onRecover,
  });
  final DoodleProject project;
  final VoidCallback? onRecover;
  @override
  Widget build(BuildContext context) => Card(
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
    ),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          const Icon(Icons.restore, size: 32),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  context.l10n.continueWhereYouLeftOff,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                AppText(
                  project.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textDirection: TextDirection.ltr,
                ),
                AppText(context.l10n.automaticallySavedOnDevice),
              ],
            ),
          ),
          const SizedBox(width: 12),
          TouchTargetScope(
            child: AppButton.secondary(
              onPressed: onRecover,
              child: AppText(context.l10n.restore),
            ),
          ),
        ],
      ),
    ),
  );
}
