part of 'timeline_strip.dart';

final class _SceneTimelineTracks extends StatelessWidget {
  const _SceneTimelineTracks({
    required this.strip,
    required this.layout,
    required this.card,
    required this.waveforms,
    required this.slot,
    required this.contentKey,
  });
  final TimelineStrip strip;
  final TimelineLayout layout;
  final Widget Function(TimelineCard) card;
  final WaveformRepository waveforms;
  final int? slot;
  final GlobalKey contentKey;

  @override
  Widget build(BuildContext context) {
    final project = strip.project, plan = strip.plan;
    final colors = Theme.of(context).colorScheme;
    final onCamera = strip.onCamera,
        onAudio = strip.onAudio,
        onMusic = strip.onMusic,
        onAdd = strip.onAdd;
    return SizedBox(
      key: contentKey,
      width: layout.width,
      height: 170,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 24,
            child: CustomPaint(
              painter: timelineRulerPainter(
                layout,
                colors.onSurfaceVariant,
                fontFamily: Theme.of(context).textTheme.bodySmall?.fontFamily,
              ),
            ),
          ),
          for (final item in layout.cards) ...[
            if (project.scenes[item.index].voiceover != null)
              Positioned(
                left: item.x,
                top: 26,
                width: item.width,
                height: 20,
                child: sceneAudioLane(
                  project.scenes[item.index],
                  item.duration,
                  (clip, region) => TimelineBand(
                    clip.clip.name,
                    Icons.mic,
                    () => strip.onAudioClip != null
                        ? strip.onAudioClip!(item.index, clip.id)
                        : onAudio(item.index),
                    compact: true,
                    audio: (region: region, repository: waveforms),
                  ),
                ),
              )
            else
              Positioned(
                left: item.x,
                top: 26,
                width: item.width,
                height: 20,
                child: Tooltip(
                  message: context.l10n.addSceneVoiceover,
                  child: InkWell(
                    onTap: () => onAudio(item.index),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Icon(
                        Icons.mic_none,
                        size: 14,
                        color: colors.outline,
                      ),
                    ),
                  ),
                ),
              ),
            if (item.duration > 0)
              for (final camera in project.scenes[item.index].cameras.where(
                (c) => FocusEffect.of(c) == null || FocusEffect.isFirst(c),
              ))
                Positioned(
                  left:
                      item.x +
                      (camera.start / item.duration * item.width).clamp(
                        0,
                        item.width,
                      ),
                  top: 49,
                  width: math
                      .max(
                        4.0,
                        ((FocusEffect.of(camera)?.end ?? camera.end) -
                                camera.start) /
                            item.duration *
                            item.width,
                      )
                      .clamp(0, item.width),
                  height: 20,
                  child: TimelineBand(
                    FocusEffect.of(camera) != null
                        ? (camera.enabled
                              ? context.l10n.focusOnSelection
                              : context.l10n.focusDisabled)
                        : '${camera.start.toStringAsFixed(1)}–${camera.end.toStringAsFixed(1)}${context.l10n.secondsUnit}',
                    camera.enabled
                        ? Icons.videocam_outlined
                        : Icons.videocam_off_outlined,
                    () => onCamera(item.index, camera),
                    compact: true,
                    color: colors.tertiaryContainer,
                    isSelected: strip.selectedCameraId == camera.id,
                  ),
                ),
            Positioned(
              left: item.x,
              top: 74,
              width: item.width,
              height: 70,
              child: card(item),
            ),
            if (item.transition != Transition.none)
              Positioned(
                left: item.x + item.width,
                top: 98,
                width: item.gap,
                height: 20,
                child: Tooltip(
                  message:
                      '${context.localizeMessage(item.transition.name)} · ${project.settings.transitionDuration}${context.l10n.secondsUnit}',
                  child: Icon(
                    item.transition == Transition.wipe
                        ? Icons.swipe_right
                        : Icons.gradient,
                    size: 18,
                    color: colors.primary,
                  ),
                ),
              ),
          ],
          if (slot != null)
            Positioned(
              left: (layout.insertionX(slot!) - 2).clamp(0, layout.width - 4),
              top: 72,
              width: 4,
              height: 74,
              child: IgnorePointer(
                child: DecoratedBox(
                  key: const ValueKey('scene-drop-indicator'),
                  decoration: BoxDecoration(
                    color: colors.primary,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
          Positioned(
            left: layout.addX,
            top: 74,
            width: layout.addWidth,
            height: 70,
            child: AppButton.secondary(
              onPressed: onAdd,
              child: const Icon(Icons.add),
            ),
          ),
          Positioned(
            left: 0,
            top: 148,
            width: layout.realWidth,
            height: 20,
            child: TimelineBand(
              project.music?.name ?? context.l10n.addBackgroundMusic,
              Icons.music_note,
              onMusic,
              compact: true,
              music: true,
              audio: project.music == null
                  ? null
                  : (
                      repository: waveforms,
                      region: AudioRegion(
                        project.music!,
                        start: 0,
                        duration: plan?.duration ?? 0,
                        loop: true,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
