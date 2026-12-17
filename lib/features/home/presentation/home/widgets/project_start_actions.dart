part of '../home_page.dart';

class ProjectStartActions extends StatelessWidget {
  const ProjectStartActions({
    super.key,
    required this.onNew,
    required this.onOpen,
    this.onVideo,
    this.videoEnabled = true,
  });
  final VoidCallback? onNew, onOpen;
  final VoidCallback? onVideo;
  final bool videoEnabled;
  @override
  Widget build(BuildContext context) => TouchTargetScope(
    child: Wrap(
      alignment: WrapAlignment.center,
      spacing: 16,
      runSpacing: 12,
      children: [
        AppButton.elevatedIcon(
          onPressed: onNew,
          icon: const Icon(Icons.add),
          style: ElevatedButton.styleFrom(minimumSize: const Size(180, 48)),
          label: AppText(context.l10n.newProject),
        ),
        AppButton.secondaryIcon(
          onPressed: onOpen,
          icon: const Icon(Icons.folder_open),
          style: OutlinedButton.styleFrom(minimumSize: const Size(180, 48)),
          label: AppText(context.l10n.openProject),
        ),
        if (onVideo != null)
          AppButton.secondaryIcon(
            onPressed: videoEnabled ? onVideo : null,
            icon: const Icon(Icons.video_library_outlined),
            label: AppText(context.l10n.videoAnnotation),
          ),
      ],
    ),
  );
}
