part of 'timeline_strip.dart';

final class _FittedTimelineTracks extends StatelessWidget {
  const _FittedTimelineTracks({
    required this.strip,
    required this.layout,
    required this.card,
    required this.waveforms,
    required this.slot,
    required this.contentKey,
    required this.viewportWidth,
    required this.audioRegions,
  });
  final TimelineStrip strip;
  final TimelineLayout layout;
  final Widget Function(TimelineCard) card;
  final WaveformRepository waveforms;
  final int? slot;
  final GlobalKey contentKey;
  final double viewportWidth;
  final List<AudioRegion> audioRegions;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final view = strip.view!.state, plan = strip.plan!;
    final music = strip.project.music;
    // The empty lane spans y=28..76. Keep existing waveform geometry intact.
    final touch = TouchTargetScope.applies(context);
    bool useFullLane(TimelineCard item) =>
        touch && strip.project.scenes[item.index].voiceover == null;

    bool visible(double x, double width) =>
        x + width >= view.start * layout.pixelsPerSecond - 40 &&
        x <= view.end * layout.pixelsPerSecond + 40;
    return SizedBox(
      key: contentKey,
      width: math.max(viewportWidth, layout.realWidth),
      height: 260,
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          for (final y in [28.0, 76.0, 124.0, 202.0, 258.0])
            Positioned(
              left: 0,
              right: 0,
              top: y,
              height: 1,
              child: ColoredBox(color: colors.outlineVariant),
            ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 28,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: strip.onSeek == null
                  ? null
                  : (d) => strip.onSeek!(
                      (d.localPosition.dx / layout.pixelsPerSecond).clamp(
                        0,
                        plan.duration,
                      ),
                    ),
              onHorizontalDragUpdate: strip.onSeek == null
                  ? null
                  : (d) => strip.onSeek!(
                      (d.localPosition.dx / layout.pixelsPerSecond).clamp(
                        0,
                        plan.duration,
                      ),
                    ),
              child: CustomPaint(
                painter: timelineRulerPainter(
                  layout,
                  colors.onSurfaceVariant,
                  start: view.start,
                  end: view.end,
                  fontFamily: Theme.of(context).textTheme.bodySmall?.fontFamily,
                ),
              ),
            ),
          ),
          for (final item in layout.cards) ...[
            if (visible(item.x, item.width)) ...[
              Positioned(
                left: item.x,
                top: useFullLane(item) ? 28 : 34,
                // Do not extend one scene's target into its neighbour.
                width: useFullLane(item) && layout.cards.length == 1
                    ? math.max(kMinInteractiveDimension, item.width)
                    : math.max(28, item.width),
                height: useFullLane(item) ? kMinInteractiveDimension : 36,
                child: strip.project.scenes[item.index].voiceover != null
                    ? sceneAudioLane(
                        strip.project.scenes[item.index],
                        item.duration,
                        (clip, region) => TimelineBand(
                          clip.clip.name,
                          Icons.mic,
                          () => strip.onAudioClip != null
                              ? strip.onAudioClip!(item.index, clip.id)
                              : strip.onAudio(item.index),
                          isSelected:
                              strip.selectedVoiceoverSceneId ==
                                  strip.project.scenes[item.index].id &&
                              (strip.selectedVoiceoverClipId == null ||
                                  strip.selectedVoiceoverClipId == clip.id),
                          audio: (region: region, repository: waveforms),
                        ),
                      )
                    : Tooltip(
                        message: context.l10n.addSceneVoiceover,
                        child: InkWell(
                          onTap: () => strip.onAudio(item.index),
                          child: const Align(
                            alignment: Alignment.centerLeft,
                            child: Icon(Icons.mic_none, size: 18),
                          ),
                        ),
                      ),
              ),
              Positioned(
                left: item.x,
                top: 130,
                width: math.max(28, item.width),
                height: 70,
                child: card(
                  TimelineCard(
                    item.index,
                    item.x,
                    math.max(28, item.width),
                    item.duration,
                    item.gap,
                    item.transition,
                  ),
                ),
              ),
              if (item.transition != Transition.none && item.gap > 0)
                Positioned(
                  left: item.x + item.width,
                  top: 151,
                  width: math.max(18, item.gap),
                  height: 28,
                  child: Tooltip(
                    message:
                        '${context.localizeMessage(item.transition.name)} · ${strip.project.settings.transitionDuration} ${context.l10n.secondsUnit}',
                    child: Icon(
                      item.transition == Transition.wipe
                          ? Icons.swipe_right
                          : Icons.gradient,
                      size: 18,
                    ),
                  ),
                ),
            ],
            for (final camera in strip.project.scenes[item.index].cameras.where(
              (c) => FocusEffect.of(c) == null || FocusEffect.isFirst(c),
            ))
              if (visible(
                item.x + camera.start * layout.pixelsPerSecond,
                ((FocusEffect.of(camera)?.end ?? camera.end) - camera.start) *
                    layout.pixelsPerSecond,
              ))
                Positioned(
                  left: item.x + camera.start * layout.pixelsPerSecond,
                  top: 82,
                  width: math.max(
                    28,
                    ((FocusEffect.of(camera)?.end ?? camera.end) -
                            camera.start) *
                        layout.pixelsPerSecond,
                  ),
                  height: 36,
                  child: TimelineCameraBand(
                    scene: strip.project.scenes[item.index],
                    camera: camera,
                    contentStart: plan.segments[item.index].contentStart,
                    selected: strip.selectedCameraId == camera.id,
                    onTap: () => strip.onCamera(item.index, camera),
                    onMenu: strip.onCameraMenu == null
                        ? null
                        : (position) =>
                              strip.onCameraMenu!(item.index, camera, position),
                    visualWidth:
                        ((FocusEffect.of(camera)?.end ?? camera.end) -
                            camera.start) *
                        layout.pixelsPerSecond,
                  ),
                ),
          ],
          if (strip.onAddCamera != null && viewportWidth >= 300)
            Positioned(
              left: (view.start * layout.pixelsPerSecond + viewportWidth - 208)
                  .clamp(0, math.max(0, layout.realWidth - 208)),
              top: 82,
              width: 200,
              height: 36,
              child: AppButton.secondaryIcon(
                onPressed: strip.onAddCamera,
                icon: const Icon(Icons.add, size: 16),
                label: AppText(
                  context.l10n.addCameraMovement,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          if (music != null)
            Positioned(
              left: 0,
              top: 210,
              width: math.max(28, layout.realWidth),
              height: 40,
              child: TimelineBand(
                music.name,
                music.drawingOnly ? Icons.draw : Icons.music_note,
                strip.onMusic,
                music: true,
                audio: (region: audioRegions.first, repository: waveforms),
                isSelected: strip.selectedMusic,
              ),
            )
          else
            Positioned(
              left: 0,
              top: 210,
              width: math.max(100, viewportWidth),
              height: 40,
              child: TimelineBand(
                context.l10n.addBackgroundMusic,
                Icons.music_note,
                strip.onMusic,
              ),
            ),
          if (slot != null)
            Positioned(
              left: (layout.insertionX(slot!) - 2).clamp(
                0,
                math.max(0, layout.width - 4),
              ),
              top: 126,
              width: 4,
              height: 76,
              child: IgnorePointer(
                child: ColoredBox(
                  key: const ValueKey('scene-drop-indicator'),
                  color: colors.primary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
