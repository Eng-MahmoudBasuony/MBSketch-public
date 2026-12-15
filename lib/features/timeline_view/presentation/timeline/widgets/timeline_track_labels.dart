part of 'timeline_strip.dart';

class _TimelineTrackLabels extends StatelessWidget {
  const _TimelineTrackLabels(this.strip, this.viewportWidth);
  final TimelineStrip strip;
  final double viewportWidth;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    Widget label(
      String title,
      IconData icon,
      double height, {
      VoidCallback? onAdd,
    }) => Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: Tooltip(
        message: title,
        child: Row(
          children: [
            Icon(icon, size: 17),
            const SizedBox(width: 6),
            if (onAdd != null && viewportWidth < 300)
              AppIconButton(
                visualDensity: VisualDensity.compact,
                tooltip: context.l10n.addCameraMovement,
                onPressed: onAdd,
                icon: const Icon(Icons.add, size: 16),
              ),
            Expanded(
              child: AppText(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ),
          ],
        ),
      ),
    );
    return SizedBox(
      width: 120,
      child: Column(
        children: [
          label(context.l10n.time, Icons.schedule, 28),
          label(context.l10n.voiceover, Icons.mic, 48),
          label(
            context.l10n.camera,
            Icons.videocam_outlined,
            48,
            onAdd: strip.onAddCamera,
          ),
          PopupMenuButton<int>(
            tooltip: context.l10n.scenes,
            onSelected: strip.onSelect,
            itemBuilder: (_) => [
              for (final (index, scene) in strip.project.scenes.indexed)
                CheckedPopupMenuItem(
                  value: index,
                  checked: index == strip.selected,
                  child: AppText(scene.name),
                ),
            ],
            child: label(context.l10n.scenes, Icons.layers_outlined, 78),
          ),
          InkWell(
            onTap: strip.onMusic,
            child: label(
              strip.project.music?.drawingOnly == true
                  ? context.l10n.drawingSound
                  : context.l10n.backgroundMusic,
              Icons.music_note,
              58,
            ),
          ),
        ],
      ),
    );
  }
}
