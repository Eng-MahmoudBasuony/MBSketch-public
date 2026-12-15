part of '../studio_dialog.dart';

class _StudioApprovalBar extends StatelessWidget {
  const _StudioApprovalBar({required this.count, required this.onAdd});
  final int count;
  final VoidCallback? onAdd;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(12),
    child: Wrap(
      spacing: 16,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        AppText(context.l10n.approvedSceneCount(count)),
        AppButton.primaryIcon(
          onPressed: onAdd,
          icon: const Icon(Icons.add_to_photos_outlined),
          label: AppText(context.l10n.addApprovedScenesProject),
        ),
      ],
    ),
  );
}
