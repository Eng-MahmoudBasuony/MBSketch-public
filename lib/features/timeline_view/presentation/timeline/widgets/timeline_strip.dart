import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';

import '../timeline_view_cubit.dart';
import '../../../../segment_preview/domain/preview_range.dart';
import '../../../../focus/domain/focus_effect.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../../core/media/application/waveform_cubit.dart';
import '../../../../../core/rendering/audio_timeline.dart';
import '../../../../scene_audio/presentation/audio_editor/widgets/audio_waveform.dart';
import '../../../../design_system/presentation/theme/timeline_colors.dart';
import 'scene_filmstrip.dart';

import 'dart:math' as math;
import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../core/rendering/timeline.dart';
import '../../../../../core/rendering/timeline_layout.dart';
import '../../../../../core/rendering/renderer.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../../design_system/presentation/typography/app_text.dart';

/// Both timeline layouts use identical scene-local placement geometry.
Widget sceneAudioLane(
  Scene scene,
  double duration,
  Widget Function(SceneAudioClip, AudioRegion) buildBand,
) => LayoutBuilder(
  builder: (context, constraints) => ClipRect(
    child: Stack(
      children: [
        for (final c in scene.audioClips)
          if (c.start < duration && duration > 0)
            Positioned(
              left: constraints.maxWidth * c.start / duration,
              top: 0,
              bottom: 0,
              width:
                  constraints.maxWidth *
                  (c.sourceDuration > 0
                      ? math.min(c.duration, duration - c.start)
                      : duration - c.start) /
                  duration,
              child: buildBand(
                c,
                AudioRegion(
                  c.clip,
                  start: 0,
                  duration: c.sourceDuration > 0
                      ? math.min(c.duration, duration - c.start)
                      : duration - c.start,
                ),
              ),
            ),
      ],
    ),
  ),
);

class TimelineStrip extends StatefulWidget {
  const TimelineStrip({
    super.key,
    required this.project,
    required this.plan,
    required this.renderer,
    required this.zoom,
    this.view,
    this.waveforms,
    this.clock,
    this.clockOffset = 0,
    this.previewRange,
    this.selectedVoiceoverSceneId,
    this.selectedVoiceoverClipId,
    this.selectedCameraId,
    this.selectedMusic = false,
    this.onSeek,
    required this.selected,
    required this.onSelect,
    required this.onMenu,
    this.onPreview,
    required this.onCamera,
    this.onAddCamera,
    this.onCameraMenu,
    required this.onAudio,
    this.onAudioClip,
    required this.onMusic,
    required this.onAdd,
    required this.onReorder,
  });
  final VoidCallback? onAddCamera;
  final void Function(int, CameraMove, Offset)? onCameraMenu;
  final DoodleProject project;
  final ProjectPlan? plan;
  final DoodleRenderer renderer;
  final WaveformRepository? waveforms;
  final double zoom;
  final TimelineViewCubit? view;
  final ValueListenable<double>? clock;
  final double clockOffset;
  final PreviewRange? previewRange;
  final String? selectedVoiceoverSceneId,
      selectedVoiceoverClipId,
      selectedCameraId;
  final bool selectedMusic;
  final ValueChanged<double>? onSeek;
  final int selected;
  final ValueChanged<int> onSelect;
  final ValueChanged<int>? onPreview;
  final void Function(int, Offset) onMenu;
  final void Function(int, CameraMove) onCamera;
  final ValueChanged<int> onAudio;
  final void Function(int sceneIndex, String clipId)? onAudioClip;
  final VoidCallback onMusic, onAdd;
  final void Function(int, int) onReorder;
  @override
  State<TimelineStrip> createState() => _TimelineStripState();
}

class _SceneDrag {
  const _SceneDrag(this.owner, this.id);
  final Object owner;
  final String id;
}

class _TimelineStripState extends State<TimelineStrip> {
  final filmstripCache = FilmstripCache();
  final _ownedWaveforms = WaveformRepository();
  WaveformRepository get _waveforms => widget.waveforms ?? _ownedWaveforms;

  final _scroll = ScrollController();
  final _vertical = ScrollController();
  StreamSubscription<TimelineViewState>? _viewSubscription;
  bool _syncing = false;
  int _syncGeneration = 0;
  bool get _accurate =>
      widget.view != null &&
      widget.plan != null &&
      identical(widget.plan!.project, widget.project);
  TimelineLayout get _layout => _accurate && _scroll.hasClients
      ? TimelineLayout.fromPlan(
          widget.plan!,
          _scroll.position.viewportDimension / widget.view!.state.span,
        )
      : TimelineLayout(widget.project, widget.zoom);
  @override
  void initState() {
    super.initState();
    _scroll.addListener(_scrolled);
    _listen();
    _updatePlan();
  }

  void _listen() {
    _viewSubscription?.cancel();
    _viewSubscription = widget.view?.stream.listen((_) {
      if (!mounted) return;
      setState(() {});
      _scheduleSync();
    });
  }

  void _scheduleSync() {
    final generation = ++_syncGeneration;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          generation != _syncGeneration ||
          !_accurate ||
          !_scroll.hasClients) {
        return;
      }
      final offset = (widget.view!.state.start * _layout.pixelsPerSecond).clamp(
        0.0,
        _scroll.position.maxScrollExtent,
      );
      if ((_scroll.offset - offset).abs() < .1) return;
      _syncing = true;
      _scroll.jumpTo(offset);
      _syncing = false;
    });
  }

  void _scrolled() {
    if (!_syncing &&
        _accurate &&
        _scroll.hasClients &&
        (_scroll.position.isScrollingNotifier.value || _edgeTimer != null)) {
      widget.view!.pan(_scroll.offset / _layout.pixelsPerSecond);
    }
  }

  final _viewport = GlobalKey();
  final _content = GlobalKey();
  Timer? _edgeTimer;
  String? _dragging, _dragProjectId;
  List<String> _dragOrder = const [];
  Offset? _pointer;
  int? _slot;
  double? _dragSpan, _dragViewport;
  ProjectPlan? _dragPlan;
  bool _dragAccurate = false;
  ProjectPlan? _audioPlan;
  List<AudioRegion> _audioRegions = const [];
  void _updatePlan() {
    if (_audioPlan == widget.plan) return;
    _audioPlan = widget.plan;
    filmstripCache.retain(widget.plan);
    _audioRegions = widget.plan == null
        ? const []
        : resolveAudioRegions(widget.plan!);
  }

  bool get _validDrag =>
      _dragging != null &&
      _dragAccurate == _accurate &&
      _dragPlan == widget.plan &&
      (!_accurate ||
          (_dragSpan == widget.view!.state.span &&
              _dragViewport ==
                  (_scroll.hasClients
                      ? _scroll.position.viewportDimension
                      : null))) &&
      _dragProjectId == widget.project.id &&
      _dragOrder.length == widget.project.scenes.length &&
      _dragOrder.indexed.every(
        (entry) => widget.project.scenes[entry.$1].id == entry.$2,
      );

  void _start(String id) {
    setState(() {
      _dragPlan = widget.plan;
      _dragAccurate = _accurate;
      _dragSpan = widget.view?.state.span;
      _dragViewport = _scroll.hasClients
          ? _scroll.position.viewportDimension
          : null;
      _dragging = id;
      _dragProjectId = widget.project.id;
      _dragOrder = widget.project.scenes.map((s) => s.id).toList();
    });
  }

  void _finish() {
    _edgeTimer?.cancel();
    _edgeTimer = null;
    _pointer = null;
    if (mounted) {
      setState(() {
        _dragging = null;
        _slot = null;
      });
    }
  }

  void _locate(Offset global) {
    if (!_validDrag) return;
    final box = _content.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    final slot = _layout.insertionAt(box.globalToLocal(global).dx);
    if (slot != _slot) setState(() => _slot = slot);
  }

  void _move(DragTargetDetails<_SceneDrag> details) {
    _pointer = details.offset;
    _locate(details.offset);
    _edgeTimer ??= Timer.periodic(const Duration(milliseconds: 16), (_) {
      if (!_validDrag || _pointer == null || !_scroll.hasClients) return;
      final box = _viewport.currentContext?.findRenderObject() as RenderBox?;
      if (box == null) return;
      final x = box.globalToLocal(_pointer!).dx;
      const edge = 48.0;
      final delta = x < edge
          ? -12.0 * (1 - x / edge).clamp(0, 1)
          : x > box.size.width - edge
          ? 12.0 * (1 - (box.size.width - x) / edge).clamp(0, 1)
          : 0.0;
      final direction = _scroll.position.axisDirection == AxisDirection.left
          ? -1
          : 1;
      final next = (_scroll.offset + delta * direction).clamp(
        0.0,
        _scroll.position.maxScrollExtent,
      );
      if (next != _scroll.offset) {
        _scroll.jumpTo(next);
        _locate(_pointer!);
      }
    });
  }

  void _drop(DragTargetDetails<_SceneDrag> details) {
    if (!_validDrag || details.data.id != _dragging || _slot == null) {
      _finish();
      return;
    }
    final from = _dragOrder.indexOf(details.data.id);
    final to = _slot! > from ? _slot! - 1 : _slot!;
    _finish();
    if (from != to) widget.onReorder(from, to);
  }

  @override
  void didUpdateWidget(TimelineStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updatePlan();
    if (widget.view != oldWidget.view) _listen();
    if (widget.project != oldWidget.project || widget.plan != oldWidget.plan) {
      _scheduleSync();
    }
    if (_dragging != null && !_validDrag) _finish();
  }

  @override
  void dispose() {
    filmstripCache.dispose();
    _edgeTimer?.cancel();
    _viewSubscription?.cancel();
    _vertical.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) =>
        _build(context, math.max(80.0, box.maxWidth - 120)),
  );
  Widget _build(BuildContext context, double viewportWidth) {
    final project = widget.project,
        plan = widget.plan,
        renderer = widget.renderer,
        selected = widget.selected,
        zoom = widget.zoom;
    final onSelect = widget.onSelect,
        onMenu = widget.onMenu,
        onCamera = widget.onCamera,
        onAudio = widget.onAudio,
        onMusic = widget.onMusic,
        onAdd = widget.onAdd;
    final layout = _accurate
            ? TimelineLayout.fromPlan(
                plan!,
                viewportWidth / widget.view!.state.span,
              )
            : TimelineLayout(project, zoom),
        colors = Theme.of(context).colorScheme;
    Widget band(
      String label,
      IconData icon,
      VoidCallback tap, {
      Color? color,
      AudioRegion? audio,
      bool music = false,
      bool isSelected = false,
    }) => Tooltip(
      message: label,
      child: InkWell(
        onTap: tap,
        child: Container(
          decoration: BoxDecoration(
            color: audio != null
                ? TimelineColors.surface(Theme.of(context), music: music)
                : isSelected
                ? colors.primaryContainer
                : color ?? colors.surfaceContainerHigh,
            border: Border.all(
              color: isSelected ? colors.primary : colors.outlineVariant,
            ),
            borderRadius: BorderRadius.circular(3),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(icon, size: _accurate ? 14 : 13),
                  const SizedBox(width: 4),
                  Expanded(
                    child: AppText(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: _accurate ? 11 : 10),
                    ),
                  ),
                ],
              ),
              if (audio != null)
                Expanded(
                  child: AudioWaveform(
                    region: audio,
                    repository: _waveforms,
                    color: TimelineColors.wave(Theme.of(context), music: music),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    Widget card(TimelineCard item) {
      final scene = project.scenes[item.index];
      final thin = _accurate && item.duration * layout.pixelsPerSecond < 28;
      Offset? doubleTapPoint;
      Widget feedback() => Material(
        elevation: 8,
        borderRadius: BorderRadius.circular(8),
        color: colors.primaryContainer,
        child: SizedBox(
          width: 180,
          height: 48,
          child: Center(
            child: AppText(
              scene.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      );
      final grip = Draggable<_SceneDrag>(
        data: _SceneDrag(this, scene.id),
        maxSimultaneousDrags: project.scenes.length > 1 ? 1 : 0,
        dragAnchorStrategy: pointerDragAnchorStrategy,
        feedback: feedback(),
        onDragStarted: () => _start(scene.id),
        onDragEnd: (_) => _finish(),
        child: MouseRegion(
          cursor: SystemMouseCursors.grab,
          child: Tooltip(
            message: context.l10n.dragReorderScenes,
            child: Padding(
              key: ValueKey('scene-drag-${scene.id}'),
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: const Icon(Icons.drag_indicator, size: 14),
            ),
          ),
        ),
      );
      final child = Container(
        key: ValueKey('timeline-scene-${scene.id}'),
        width: item.width,
        height: 70,
        decoration: BoxDecoration(
          color: item.index == selected
              ? colors.primaryContainer.withValues(alpha: .35)
              : colors.surfaceContainerHigh,
          border: Border.all(
            color: item.index == selected
                ? colors.primary
                : colors.outlineVariant,
            width: item.index == selected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(4),
        ),
        child: _accurate
            ? Row(
                children: [
                  grip,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: AppText(
                                  scene.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                              ),
                              if (item.width >= 280)
                                AppText(
                                  '${item.duration.toStringAsFixed(1)} ${context.l10n.secondsUnit}',
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                            ],
                          ),
                        ),
                        if (plan != null)
                          Expanded(
                            child: SceneFilmstrip(
                              plan: plan.segments[item.index].plan,
                              settings: plan.project.settings,
                              renderer: renderer,
                              cache: filmstripCache,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              )
            : Column(
                children: [
                  SizedBox(
                    height: 19,
                    child: Row(
                      children: [
                        grip,
                        if (item.width >= 48)
                          Expanded(
                            child: AppText(
                              ' ${scene.name}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                        if (item.width >= 64)
                          AppText(
                            '${item.duration.toStringAsFixed(1)}s ',
                            style: const TextStyle(fontSize: 10),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: plan == null
                        ? const SizedBox()
                        : Align(
                            alignment: Alignment.centerLeft,
                            child: AspectRatio(
                              aspectRatio: project.settings.size.aspectRatio,
                              child: CustomPaint(
                                painter: ScenePainter(
                                  renderer: renderer,
                                  plan: plan,
                                  time: 0,
                                  editorScene: item.index,
                                  editorSceneId: scene.id,
                                ),
                              ),
                            ),
                          ),
                  ),
                ],
              ),
      );
      return LongPressDraggable<_SceneDrag>(
        data: _SceneDrag(this, scene.id),
        maxSimultaneousDrags: project.scenes.length > 1 ? 1 : 0,
        dragAnchorStrategy: pointerDragAnchorStrategy,
        feedback: feedback(),
        onDragStarted: () => _start(scene.id),
        onDragEnd: (_) => _finish(),
        child: Tooltip(
          triggerMode: TooltipTriggerMode.manual,
          message: '${scene.name} · ${item.duration.toStringAsFixed(1)}s',
          child: Opacity(
            opacity: _dragging == scene.id ? .35 : 1,
            child: Stack(
              children: [
                GestureDetector(
                  onTap: () => onSelect(item.index),
                  onSecondaryTapUp: (d) => onMenu(item.index, d.globalPosition),
                  onDoubleTapDown: (d) => doubleTapPoint = d.globalPosition,
                  onDoubleTap: () {
                    if (doubleTapPoint != null) {
                      onMenu(item.index, doubleTapPoint!);
                    }
                  },
                  child: thin
                      ? Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            width: math.max(
                              1,
                              item.duration * layout.pixelsPerSecond,
                            ),
                            decoration: BoxDecoration(
                              color: item.index == selected
                                  ? colors.primaryContainer
                                  : colors.surfaceContainerHigh,
                              border: Border.all(
                                color: item.index == selected
                                    ? colors.primary
                                    : colors.outlineVariant,
                              ),
                            ),
                          ),
                        )
                      : child,
                ),
                if (!thin)
                  Positioned(
                    bottom: 2,
                    left: 2,
                    child: Material(
                      color: colors.surface.withValues(alpha: .92),
                      shape: const CircleBorder(),
                      child: AppIconButton(
                        key: ValueKey('scene-preview-${scene.id}'),
                        tooltip: context.l10n.previewScene,
                        style: IconButton.styleFrom(
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: widget.onPreview == null
                            ? null
                            : () => widget.onPreview!(item.index),
                        icon: const Icon(Icons.play_circle_outline, size: 18),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints.tightFor(
                          width: 28,
                          height: 28,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    if (_accurate) return _tracks(context, layout, viewportWidth, band, card);
    return DragTarget<_SceneDrag>(
      key: _viewport,
      onWillAcceptWithDetails: (details) => identical(details.data.owner, this),
      onMove: _move,
      onLeave: (_) {
        _edgeTimer?.cancel();
        _edgeTimer = null;
        _pointer = null;
        setState(() => _slot = null);
      },
      onAcceptWithDetails: _drop,
      builder: (context, candidates, rejected) => SingleChildScrollView(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          key: _content,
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
                  painter: _Ruler(
                    layout,
                    colors.onSurfaceVariant,
                    fontFamily: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.fontFamily,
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
                      (clip, region) => band(
                        clip.clip.name,
                        Icons.mic,
                        () => widget.onAudioClip != null
                            ? widget.onAudioClip!(item.index, clip.id)
                            : onAudio(item.index),
                        audio: region,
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
                      child: band(
                        FocusEffect.of(camera) != null
                            ? (camera.enabled
                                  ? context.l10n.focusOnSelection
                                  : context.l10n.focusDisabled)
                            : '${camera.start.toStringAsFixed(1)}–${camera.end.toStringAsFixed(1)}s',
                        camera.enabled
                            ? Icons.videocam_outlined
                            : Icons.videocam_off_outlined,
                        () => onCamera(item.index, camera),
                        color: colors.tertiaryContainer,
                        isSelected: widget.selectedCameraId == camera.id,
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
              if (_slot != null && _validDrag)
                Positioned(
                  left: (layout.insertionX(_slot!) - 2).clamp(
                    0,
                    layout.width - 4,
                  ),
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
                child: band(
                  project.music?.name ?? context.l10n.addBackgroundMusic,
                  Icons.music_note,
                  onMusic,
                  music: true,
                  audio: project.music == null
                      ? null
                      : AudioRegion(
                          project.music!,
                          start: 0,
                          duration: plan?.duration ?? 0,
                          loop: true,
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tracks(
    BuildContext context,
    TimelineLayout layout,
    double viewportWidth,
    Widget Function(
      String,
      IconData,
      VoidCallback, {
      Color? color,
      AudioRegion? audio,
      bool music,
      bool isSelected,
    })
    band,
    Widget Function(TimelineCard) card,
  ) {
    final colors = Theme.of(context).colorScheme;
    final view = widget.view!.state, plan = widget.plan!;
    final music = widget.project.music;
    bool visible(double x, double width) =>
        x + width >= view.start * layout.pixelsPerSecond - 40 &&
        x <= view.end * layout.pixelsPerSecond + 40;
    Widget label(String title, IconData icon, double height) => Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: Tooltip(
        message: context.localizeMessage(title),
        child: Row(
          children: [
            Icon(icon, size: 17),
            const SizedBox(width: 6),
            if (title == 'Camera' &&
                widget.onAddCamera != null &&
                viewportWidth < 300)
              AppIconButton(
                visualDensity: VisualDensity.compact,
                tooltip: context.l10n.addCameraMovement,
                onPressed: widget.onAddCamera,
                icon: const Icon(Icons.add, size: 16),
              ),
            Expanded(
              child: AppText(
                context.localizeMessage(title),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ),
          ],
        ),
      ),
    );
    final content = SizedBox(
      key: _content,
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
              onTapDown: widget.onSeek == null
                  ? null
                  : (d) => widget.onSeek!(
                      (d.localPosition.dx / layout.pixelsPerSecond).clamp(
                        0,
                        plan.duration,
                      ),
                    ),
              onHorizontalDragUpdate: widget.onSeek == null
                  ? null
                  : (d) => widget.onSeek!(
                      (d.localPosition.dx / layout.pixelsPerSecond).clamp(
                        0,
                        plan.duration,
                      ),
                    ),
              child: CustomPaint(
                painter: _Ruler(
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
                top: 34,
                width: math.max(28, item.width),
                height: 36,
                child: widget.project.scenes[item.index].voiceover != null
                    ? sceneAudioLane(
                        widget.project.scenes[item.index],
                        item.duration,
                        (clip, region) => band(
                          clip.clip.name,
                          Icons.mic,
                          () => widget.onAudioClip != null
                              ? widget.onAudioClip!(item.index, clip.id)
                              : widget.onAudio(item.index),
                          isSelected:
                              widget.selectedVoiceoverSceneId ==
                                  widget.project.scenes[item.index].id &&
                              (widget.selectedVoiceoverClipId == null ||
                                  widget.selectedVoiceoverClipId == clip.id),
                          audio: region,
                        ),
                      )
                    : Tooltip(
                        message: context.l10n.addSceneVoiceover,
                        child: InkWell(
                          onTap: () => widget.onAudio(item.index),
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
                        '${context.localizeMessage(item.transition.name)} · ${widget.project.settings.transitionDuration} ${context.l10n.secondsUnit}',
                    child: Icon(
                      item.transition == Transition.wipe
                          ? Icons.swipe_right
                          : Icons.gradient,
                      size: 18,
                    ),
                  ),
                ),
            ],
            for (final camera
                in widget.project.scenes[item.index].cameras.where(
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
                  child: _cameraBand(
                    item.index,
                    camera,
                    band,
                    colors,
                    ((FocusEffect.of(camera)?.end ?? camera.end) -
                            camera.start) *
                        layout.pixelsPerSecond,
                  ),
                ),
          ],
          if (widget.onAddCamera != null && viewportWidth >= 300)
            Positioned(
              left: (view.start * layout.pixelsPerSecond + viewportWidth - 208)
                  .clamp(0, math.max(0, layout.realWidth - 208)),
              top: 82,
              width: 200,
              height: 36,
              child: AppButton.secondaryIcon(
                onPressed: widget.onAddCamera,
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
              child: band(
                music.name,
                music.drawingOnly ? Icons.draw : Icons.music_note,
                widget.onMusic,
                music: true,
                audio: _audioRegions.first,
                isSelected: widget.selectedMusic,
              ),
            )
          else
            Positioned(
              left: 0,
              top: 210,
              width: math.max(100, viewportWidth),
              height: 40,
              child: band(
                context.l10n.addBackgroundMusic,
                Icons.music_note,
                widget.onMusic,
              ),
            ),
          if (_slot != null && _validDrag)
            Positioned(
              left: (layout.insertionX(_slot!) - 2).clamp(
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
    return Focus(
      onKeyEvent: (_, event) {
        if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
          return KeyEventResult.ignored;
        }
        if (event.logicalKey == LogicalKeyboardKey.arrowLeft ||
            event.logicalKey == LogicalKeyboardKey.arrowRight) {
          widget.view!.pan(
            view.start +
                view.span *
                    (event.logicalKey == LogicalKeyboardKey.arrowLeft
                        ? -.1
                        : .1),
          );
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: NotificationListener<ScrollMetricsNotification>(
          onNotification: (notification) {
            if (notification.metrics.axis == Axis.horizontal) _scheduleSync();
            return false;
          },
          child: Scrollbar(
            thumbVisibility: true,
            controller: _vertical,
            child: SingleChildScrollView(
              controller: _vertical,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 120,
                    child: Column(
                      children: [
                        label('Time', Icons.schedule, 28),
                        label('Voiceover', Icons.mic, 48),
                        label('Camera', Icons.videocam_outlined, 48),
                        PopupMenuButton<int>(
                          tooltip: context.l10n.scenes,
                          onSelected: widget.onSelect,
                          itemBuilder: (_) => [
                            for (final (index, scene)
                                in widget.project.scenes.indexed)
                              CheckedPopupMenuItem(
                                value: index,
                                checked: index == widget.selected,
                                child: AppText(scene.name),
                              ),
                          ],
                          child: label('Scenes', Icons.layers_outlined, 78),
                        ),
                        InkWell(
                          onTap: widget.onMusic,
                          child: label(
                            music?.drawingOnly == true
                                ? 'Drawing sound'
                                : 'Background music',
                            Icons.music_note,
                            58,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SizedBox(
                      height: 276,
                      child: Stack(
                        children: [
                          Listener(
                            onPointerSignal: (event) {
                              if (event is PointerScrollEvent &&
                                  (HardwareKeyboard.instance.isControlPressed ||
                                      HardwareKeyboard
                                          .instance
                                          .isMetaPressed)) {
                                GestureBinding.instance.pointerSignalResolver
                                    .register(event, (_) {
                                      if (_dragging != null) _finish();
                                      final fraction =
                                          (event.localPosition.dx /
                                                  viewportWidth)
                                              .clamp(0.0, 1.0);
                                      widget.view!.zoom(
                                        event.scrollDelta.dy > 0 ? 1.25 : .8,
                                        fraction: fraction,
                                      );
                                    });
                              }
                            },
                            child: DragTarget<_SceneDrag>(
                              key: _viewport,
                              onWillAcceptWithDetails: (d) =>
                                  identical(d.data.owner, this),
                              onMove: _move,
                              onLeave: (_) {
                                _edgeTimer?.cancel();
                                _edgeTimer = null;
                                _pointer = null;
                                setState(() => _slot = null);
                              },
                              onAcceptWithDetails: _drop,
                              builder: (_, candidates, rejected) =>
                                  RawScrollbar(
                                    controller: _scroll,
                                    thumbVisibility: true,
                                    interactive: true,
                                    thickness: 10,
                                    minThumbLength: 48,
                                    thumbColor: colors.onSurfaceVariant
                                        .withValues(alpha: .6),
                                    radius: const Radius.circular(6),
                                    child: SingleChildScrollView(
                                      controller: _scroll,
                                      scrollDirection: Axis.horizontal,
                                      child: content,
                                    ),
                                  ),
                            ),
                          ),
                          if (widget.previewRange != null ||
                              widget.clock != null)
                            Positioned(
                              left: 0,
                              right: 0,
                              top: 0,
                              height: 260,
                              child: IgnorePointer(
                                child: RepaintBoundary(
                                  child: CustomPaint(
                                    painter: _TimelineOverlay(
                                      widget.clock,
                                      widget.clockOffset,
                                      view,
                                      widget.previewRange,
                                      colors.primary,
                                      colors.error,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _cameraBand(
    int index,
    CameraMove camera,
    Widget Function(
      String,
      IconData,
      VoidCallback, {
      Color? color,
      AudioRegion? audio,
      bool music,
      bool isSelected,
    })
    band,
    ColorScheme colors,
    double visualWidth,
  ) {
    final effect = FocusEffect.of(camera);
    var title =
        '${camera.start.toStringAsFixed(2)}–${camera.end.toStringAsFixed(2)} ${context.l10n.secondsUnit}';
    if (effect != null) {
      final targets = widget.project.scenes[index].graphics.where(
        (g) => effect.targetIds.contains(g.id),
      );
      title =
          '${(camera.enabled ? context.l10n.focus : context.l10n.focusDisabled)}: ${targets.isEmpty ? context.l10n.missingFocusTargets : targets.map((g) => g.name).join(' · ')}';
    }
    final item = widget.plan!.segments[index];
    final interval =
        '\u2066${(item.contentStart + camera.start).toStringAsFixed(2)}–${(item.contentStart + (effect?.end ?? camera.end)).toStringAsFixed(2)}\u2069 ${context.l10n.secondsUnit}';
    final details = effect == null
        ? '$title · $interval'
        : '$title · $interval\n${context.l10n.focusTransitionS}: ${effect.transition.toStringAsFixed(2)} · ${context.l10n.focusHoldS}: ${effect.hold.toStringAsFixed(2)}${effect.returnToStart ? ' · ${context.l10n.returnTransitionS}: ${effect.returnTransition.toStringAsFixed(2)}' : ''}';
    return GestureDetector(
      onSecondaryTapDown: widget.onCameraMenu == null
          ? null
          : (d) => widget.onCameraMenu!(index, camera, d.globalPosition),
      onLongPressStart: widget.onCameraMenu == null
          ? null
          : (d) => widget.onCameraMenu!(index, camera, d.globalPosition),
      child: Tooltip(
        message: details,
        child: visualWidth < 28
            ? Semantics(
                label: details,
                button: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => widget.onCamera(index, camera),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: math.max(1, visualWidth),
                      decoration: BoxDecoration(
                        color: widget.selectedCameraId == camera.id
                            ? colors.primaryContainer
                            : colors.tertiaryContainer,
                        border: Border.all(
                          color: widget.selectedCameraId == camera.id
                              ? colors.primary
                              : colors.tertiary,
                        ),
                      ),
                    ),
                  ),
                ),
              )
            : Stack(
                children: [
                  Positioned.fill(
                    child: band(
                      title,
                      camera.enabled
                          ? Icons.videocam_outlined
                          : Icons.videocam_off_outlined,
                      () => widget.onCamera(index, camera),
                      color: colors.tertiaryContainer,
                      isSelected: widget.selectedCameraId == camera.id,
                    ),
                  ),
                  if (effect != null && effect.end > effect.start)
                    Positioned(
                      left: 3,
                      right: 3,
                      bottom: 2,
                      height: 3,
                      child: IgnorePointer(
                        child: Row(
                          children: [
                            Expanded(
                              flex: math.max(
                                1,
                                (effect.transition * 1000).round(),
                              ),
                              child: ColoredBox(color: colors.tertiary),
                            ),
                            Expanded(
                              flex: math.max(1, (effect.hold * 1000).round()),
                              child: ColoredBox(
                                color: colors.tertiary.withValues(alpha: .35),
                              ),
                            ),
                            if (effect.returnToStart)
                              Expanded(
                                flex: math.max(
                                  1,
                                  (effect.returnTransition * 1000).round(),
                                ),
                                child: ColoredBox(color: colors.tertiary),
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class _Ruler extends CustomPainter {
  const _Ruler(
    this.layout,
    this.color, {
    this.start = 0,
    this.end,
    this.fontFamily,
  });
  final String? fontFamily;
  final double start;
  final double? end;
  final TimelineLayout layout;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (
      var t = (start / layout.tickInterval).floor() * layout.tickInterval;
      t <=
          (end ?? layout.realWidth / layout.pixelsPerSecond) +
              layout.tickInterval;
      t += layout.tickInterval
    ) {
      final x = t * layout.pixelsPerSecond;
      canvas.drawLine(Offset(x, 18), Offset(x, 24), paint);
      for (var minor = 1; minor < 5; minor++) {
        final px =
            (t + layout.tickInterval * minor / 5) * layout.pixelsPerSecond;
        canvas.drawLine(
          Offset(px, 21),
          Offset(px, 24),
          paint..color = color.withValues(alpha: .4),
        );
      }
      paint.color = color;
      final seconds = t.round();
      final label = TextPainter(
        text: TextSpan(
          text: layout.tickInterval < 1
              ? t.toStringAsFixed(1)
              : '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}',
          style: TextStyle(fontSize: 11, color: color, fontFamily: fontFamily),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(canvas, Offset(x + 3, 0));
      label.dispose();
    }
  }

  @override
  bool shouldRepaint(_Ruler old) => old.layout != layout || old.color != color;
}

class _TimelineOverlay extends CustomPainter {
  _TimelineOverlay(
    this.clock,
    this.clockOffset,
    this.view,
    this.range,
    this.color,
    this.head,
  ) : super(repaint: clock);
  final ValueListenable<double>? clock;
  final double clockOffset;
  final TimelineViewState view;
  final PreviewRange? range;
  final Color color, head;
  @override
  void paint(Canvas canvas, Size size) {
    double x(double time) => (time - view.start) / view.span * size.width;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    if (range != null) {
      canvas.drawRect(
        Rect.fromLTRB(x(range!.start), 28, x(range!.end), size.height),
        Paint()..color = color.withValues(alpha: .10),
      );
      final edges = Paint()
        ..color = color
        ..strokeWidth = 1.5;
      for (final t in [range!.start, range!.end]) {
        canvas.drawLine(Offset(x(t), 0), Offset(x(t), size.height), edges);
      }
    }
    if (clock != null) {
      final px = x(clock!.value + clockOffset);
      canvas.drawLine(
        Offset(px, 0),
        Offset(px, size.height),
        Paint()
          ..color = head
          ..strokeWidth = 1.5,
      );
      canvas.drawPath(
        Path()
          ..moveTo(px - 7, 0)
          ..lineTo(px + 7, 0)
          ..lineTo(px + 7, 9)
          ..lineTo(px, 14)
          ..lineTo(px - 7, 9)
          ..close(),
        Paint()..color = head,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TimelineOverlay old) =>
      old.clock != clock ||
      old.clockOffset != clockOffset ||
      old.view != view ||
      old.range != range ||
      old.color != color ||
      old.head != head;
}
