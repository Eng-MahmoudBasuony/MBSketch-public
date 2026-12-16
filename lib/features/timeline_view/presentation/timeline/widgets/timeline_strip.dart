import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../core/media/waveform_cubit.dart';
import '../../../../../core/rendering/audio_timeline.dart';
import '../../../../../core/rendering/renderer.dart';
import '../../../../../core/rendering/timeline.dart';
import '../../../../../core/rendering/timeline_layout.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/layout/touch_target_scope.dart';
import '../../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../../focus/domain/focus_effect.dart';
import '../../../../segment_preview/domain/preview_range.dart';
import '../scene_reorder_session.dart';
import '../timeline_edge_scroll.dart';
import '../timeline_view_cubit.dart';
import 'scene_audio_lane.dart';
import 'scene_filmstrip.dart';
import 'timeline_band.dart';
import 'timeline_camera_band.dart';
import 'timeline_painters.dart';
import 'timeline_scene_card.dart';

export 'scene_audio_lane.dart' show sceneAudioLane;

part 'fitted_timeline_tracks.dart';

part 'scene_timeline_tracks.dart';
part 'fitted_timeline_viewport.dart';
part 'timeline_track_labels.dart';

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
        (_scroll.position.isScrollingNotifier.value || _edge.active)) {
      widget.view!.pan(_scroll.offset / _layout.pixelsPerSecond);
    }
  }

  final _viewport = GlobalKey();
  final _content = GlobalKey();
  late final _edge = TimelineEdgeScroll(
    scroll: _scroll,
    viewport: _viewport,
    canScroll: () => _validDrag,
    locate: _locate,
  );
  SceneReorderSession? _drag;

  int? _slot;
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

  FittedTimelineScale? get _fittedScale => _accurate
      ? (
          span: widget.view!.state.span,
          viewport: _scroll.hasClients
              ? _scroll.position.viewportDimension
              : null,
        )
      : null;

  bool get _validDrag =>
      _drag?.matches(
        project: widget.project,
        plan: widget.plan,
        scale: _fittedScale,
      ) ??
      false;

  void _start(String id) {
    setState(() {
      _drag = SceneReorderSession(
        sceneId: id,
        project: widget.project,
        plan: widget.plan,
        scale: _fittedScale,
      );
    });
  }

  void _leave(TimelineSceneDrag? _) {
    _edge.stop();
    setState(() => _slot = null);
  }

  void _finish() {
    _edge.stop();
    if (mounted) {
      setState(() {
        _drag = null;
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

  void _drop(DragTargetDetails<TimelineSceneDrag> details) {
    final move = _validDrag ? _drag?.resolve(details.data.id, _slot) : null;
    _finish();
    if (move != null) widget.onReorder(move.from, move.to);
  }

  @override
  void didUpdateWidget(TimelineStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_accurate ||
        !identical(widget.project, oldWidget.project) ||
        !identical(widget.renderer, oldWidget.renderer) ||
        !identical(widget.plan, oldWidget.plan) ||
        widget.zoom != oldWidget.zoom ||
        (widget.onPreview == null) != (oldWidget.onPreview == null)) {
      _overviewCards.clear();
    }
    _updatePlan();
    if (widget.view != oldWidget.view) _listen();
    if (widget.project != oldWidget.project || widget.plan != oldWidget.plan) {
      _scheduleSync();
    }
    if (_drag != null && !_validDrag) _finish();
  }

  @override
  void dispose() {
    filmstripCache.dispose();
    _edge.stop();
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

  // Overview mounts every scene. Keep at most one card per current scene.
  // Fitted tracks already cull offscreen cards and change scale on zoom.
  final _overviewCards = <int, TimelineSceneCard>{};

  Widget _build(BuildContext context, double viewportWidth) {
    final project = widget.project, plan = widget.plan, zoom = widget.zoom;
    final layout = _accurate
        ? TimelineLayout.fromPlan(
            plan!,
            viewportWidth / widget.view!.state.span,
          )
        : TimelineLayout(project, zoom);
    Widget card(TimelineCard item) {
      final scene = project.scenes[item.index];
      final selected = widget.selected == item.index;
      final dragging = _drag?.sceneId == scene.id;
      final cached = _overviewCards[item.index];
      if (!_accurate &&
          cached != null &&
          cached.selected == selected &&
          cached.dragging == dragging) {
        return cached;
      }
      final card = TimelineSceneCard(
        item: item,
        project: project,
        plan: plan,
        renderer: widget.renderer,
        filmstripCache: filmstripCache,
        selected: selected,
        fitted: _accurate,
        visualWidth: item.duration * layout.pixelsPerSecond,
        drag: TimelineSceneDrag(this, scene.id),
        dragging: dragging,
        onStart: () => _start(scene.id),
        onFinish: _finish,
        // Always dispatch through the latest callbacks, even on a reused card.
        onSelect: (index) => widget.onSelect(index),
        onMenu: (index, point) => widget.onMenu(index, point),
        onPreview: widget.onPreview == null
            ? null
            : (index) => widget.onPreview?.call(index),
      );
      if (!_accurate) _overviewCards[item.index] = card;
      return card;
    }

    if (_accurate) return _tracks(context, layout, viewportWidth, card);
    return DragTarget<TimelineSceneDrag>(
      key: _viewport,
      onWillAcceptWithDetails: (details) => identical(details.data.owner, this),
      onMove: (details) => _edge.move(details.offset),
      onLeave: _leave,
      onAcceptWithDetails: _drop,
      builder: (context, candidates, rejected) => SingleChildScrollView(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        child: _SceneTimelineTracks(
          strip: widget,
          layout: layout,
          card: card,
          waveforms: _waveforms,
          slot: _validDrag ? _slot : null,
          contentKey: _content,
        ),
      ),
    );
  }

  void _zoomAtPointer(PointerSignalEvent event, double viewportWidth) {
    if (event is! PointerScrollEvent) return;
    final keyboard = HardwareKeyboard.instance;
    if (!keyboard.isControlPressed && !keyboard.isMetaPressed) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      if (_drag != null) _finish();
      final fraction = (event.localPosition.dx / viewportWidth).clamp(0.0, 1.0);
      widget.view!.zoom(
        event.scrollDelta.dy > 0 ? 1.25 : .8,
        fraction: fraction,
      );
    });
  }

  Widget _tracks(
    BuildContext context,
    TimelineLayout layout,
    double viewportWidth,
    Widget Function(TimelineCard) card,
  ) {
    final colors = Theme.of(context).colorScheme;
    final content = _FittedTimelineTracks(
      strip: widget,
      layout: layout,
      card: card,
      waveforms: _waveforms,
      slot: _validDrag ? _slot : null,
      contentKey: _content,
      viewportWidth: viewportWidth,
      audioRegions: _audioRegions,
    );
    return _FittedTimelineViewport(
      strip: widget,
      viewportWidth: viewportWidth,
      vertical: _vertical,
      onMetricsChanged: _scheduleSync,
      tracks: Listener(
        onPointerSignal: (event) => _zoomAtPointer(event, viewportWidth),
        child: DragTarget<TimelineSceneDrag>(
          key: _viewport,
          onWillAcceptWithDetails: (d) => identical(d.data.owner, this),
          onMove: (details) => _edge.move(details.offset),
          onLeave: _leave,
          onAcceptWithDetails: _drop,
          builder: (_, candidates, rejected) => RawScrollbar(
            controller: _scroll,
            thumbVisibility: true,
            interactive: true,
            thickness: 10,
            minThumbLength: 48,
            thumbColor: colors.onSurfaceVariant.withValues(alpha: .6),
            radius: const Radius.circular(6),
            child: SingleChildScrollView(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}
