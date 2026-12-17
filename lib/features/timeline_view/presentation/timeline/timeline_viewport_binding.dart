part of 'timeline_panel.dart';

mixin _TimelineViewportBinding on State<TimelinePanel> {
  final view = TimelineViewCubit();
  @override
  void initState() {
    super.initState();
    _configure();
  }

  void _configure() {
    view.configure(widget.plan?.duration ?? .1);
    if (view.state.fit == TimelineFit.project) _fit(TimelineFit.project);
    if (view.state.fit == TimelineFit.scene) _fit(TimelineFit.scene);
    if (view.state.fit == TimelineFit.selection) {
      if (widget.selectionRange == null) {
        view.pan(view.state.start);
      } else {
        _fit(TimelineFit.selection);
      }
    }
  }

  @override
  void didUpdateWidget(TimelinePanel old) {
    super.didUpdateWidget(old);
    if (widget.projectId != old.projectId) {
      view.fit(TimelineFit.project, 0, widget.plan?.duration ?? .1);
    }
    if (widget.plan != old.plan ||
        widget.sceneId != old.sceneId ||
        widget.selectionRange != old.selectionRange) {
      _configure();
    }
    if (widget.fitRequest != old.fitRequest ||
        widget.playbackFit != old.playbackFit ||
        (widget.scopeRange != old.scopeRange &&
            view.state.fit != TimelineFit.manual)) {
      if (widget.playbackFit != null && widget.scopeRange != null) {
        view.fit(
          widget.playbackFit!,
          widget.scopeRange!.$1,
          widget.scopeRange!.$2,
        );
      }
    }
  }

  void _choose(TimelineFit mode) {
    widget.onScopeChanged?.call(mode);
    if (widget.onScopeChanged == null) _fit(mode);
    // Re-selecting the same intent also restores its fit after manual navigation.
    if (widget.playbackFit == mode && widget.scopeRange != null) {
      view.fit(mode, widget.scopeRange!.$1, widget.scopeRange!.$2);
    }
  }

  void _fit(TimelineFit mode) {
    if (widget.playbackFit == mode && widget.scopeRange != null) {
      view.fit(mode, widget.scopeRange!.$1, widget.scopeRange!.$2);
      return;
    }
    final plan = widget.plan;
    if (mode == TimelineFit.project) {
      view.fit(mode, 0, plan?.duration ?? .1);
      return;
    }
    if (mode == TimelineFit.selection) {
      final range = widget.selectionRange;
      if (range != null) view.fit(mode, range.$1, range.$2);
      return;
    }
    for (final segment in plan?.segments ?? <SceneSegment>[]) {
      if (segment.plan.scene.id == widget.sceneId) {
        view.fit(mode, segment.start, segment.end);
        return;
      }
    }
  }

  void _zoom(double factor) {
    final time = widget.currentTime(), state = view.state;
    final visible = time >= state.start && time <= state.end;
    view.zoom(
      factor,
      anchor: visible ? time : null,
      fraction: visible ? (time - state.start) / state.span : .5,
    );
  }

  @override
  void dispose() {
    view.close();
    super.dispose();
  }
}
