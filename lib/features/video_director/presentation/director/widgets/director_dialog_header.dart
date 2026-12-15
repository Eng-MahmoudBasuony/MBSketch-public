part of '../director_dialog.dart';

class _DirectorDialogHeader extends StatelessWidget {
  const _DirectorDialogHeader({required this.busy, required this.onStop});
  final bool busy;
  final VoidCallback onStop;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(12),
    child: Row(
      children: [
        Expanded(
          child: AppText(
            context.l10n.videoDirector,
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        if (busy)
          AppButton.textIcon(
            onPressed: onStop,
            icon: const Icon(Icons.stop),
            label: AppText(context.l10n.stop),
          ),
        AppIconButton(
          key: const ValueKey('director-close'),
          tooltip: context.l10n.close,
          onPressed: busy ? null : () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close),
        ),
      ],
    ),
  );
}
