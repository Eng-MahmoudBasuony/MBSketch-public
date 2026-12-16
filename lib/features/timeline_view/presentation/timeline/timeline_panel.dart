import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/rendering/timeline.dart';
import '../../../../l10n/app_strings.dart';
import 'timeline_view_cubit.dart';
import 'widgets/timeline_panel_layout.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../design_system/presentation/typography/app_text.dart';

/// Controls only the temporal viewport. Playback controls remain editor-owned.
class TimelinePanel extends StatefulWidget {
  const TimelinePanel({
    super.key,
    required this.projectId,
    required this.plan,
    required this.sceneId,
    this.selectionRange,
    this.playbackFit,
    this.onScopeChanged,
    this.scopeRange,
    this.fitRequest = 0,
    required this.currentTime,
    required this.playbackControls,
    this.rangeControls,
    required this.tracks,
    required this.onAdd,
  });
  final String projectId, sceneId;
  final VoidCallback onAdd;
  final ProjectPlan? plan;
  final (double, double)? selectionRange;
  final TimelineFit? playbackFit;
  final ValueChanged<TimelineFit>? onScopeChanged;
  final (double, double)? scopeRange;
  final int fitRequest;
  final double Function() currentTime;
  final Widget playbackControls;
  final Widget? rangeControls;
  final Widget Function(TimelineViewCubit) tracks;
  @override
  State<TimelinePanel> createState() => _TimelinePanelState();
}

class _TimelinePanelState extends State<TimelinePanel> {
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

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerLow,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: colors.outlineVariant)),
        ),
        child: TimelinePanelLayout(
          tracks: widget.tracks(view),
          controls: BlocBuilder<TimelineViewCubit, TimelineViewState>(
            bloc: view,
            builder: (context, state) => LayoutBuilder(
              builder: (context, constraints) {
                final active = widget.playbackFit ?? state.fit;
                final available =
                    constraints.maxWidth /
                    MediaQuery.textScalerOf(context).scale(1);
                final narrow = available < 1100;
                final entries = [
                  (TimelineFit.project, context.l10n.fitProject),
                  (TimelineFit.scene, context.l10n.fitCurrentScene),
                  (TimelineFit.selection, context.l10n.fitSelection),
                ];
                bool enabled(TimelineFit mode) =>
                    mode != TimelineFit.selection ||
                    widget.onScopeChanged != null ||
                    widget.selectionRange != null;
                final fits = Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: colors.outlineVariant),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  padding: const EdgeInsets.all(3),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final (mode, title) in entries)
                        AppButton.text(
                          key: ValueKey('timeline-fit-${mode.name}'),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(118, 36),
                            backgroundColor: active == mode
                                ? colors.primaryContainer
                                : null,
                            foregroundColor: active == mode
                                ? colors.onPrimaryContainer
                                : colors.onSurfaceVariant,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                          onPressed: enabled(mode) ? () => _choose(mode) : null,
                          child: AppText(title),
                        ),
                    ],
                  ),
                );
                final scopeMenu = PopupMenuButton<TimelineFit>(
                  tooltip: context.l10n.displayPlaybackRange,
                  onSelected: _choose,
                  itemBuilder: (_) => [
                    for (final (mode, title) in entries)
                      CheckedPopupMenuItem(
                        value: mode,
                        checked: active == mode,
                        enabled: enabled(mode),
                        child: AppText(title),
                      ),
                  ],
                  child: Container(
                    constraints: const BoxConstraints(
                      minHeight: kMinInteractiveDimension,
                    ),
                    padding: const EdgeInsets.all(10),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: AppText(
                            entries
                                    .where((e) => e.$1 == active)
                                    .firstOrNull
                                    ?.$2 ??
                                context.l10n.timelineView,
                          ),
                        ),
                        const Icon(Icons.expand_more, size: 18),
                      ],
                    ),
                  ),
                );
                final navigation = Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    AppButton.secondaryIcon(
                      onPressed: () {
                        final time = widget.currentTime();
                        if (time < state.start || time > state.end) {
                          view.pan(time - state.span * .5);
                        }
                      },
                      icon: const Icon(Icons.my_location, size: 18),
                      label: AppText(context.l10n.showPlayhead),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppIconButton(
                          tooltip: context.l10n.timelineZoomOut,
                          onPressed: () => _zoom(1.25),
                          icon: const Icon(Icons.remove),
                        ),
                        Flexible(
                          child: Tooltip(
                            message: context.l10n.visibleTime,
                            child: AppText(
                              '${context.l10n.displayedPeriod}: \u2066${state.span.toStringAsFixed(1)}\u2069 ${context.l10n.secondsUnit}',
                              style: Theme.of(context).textTheme.labelMedium,
                            ),
                          ),
                        ),
                        AppIconButton(
                          tooltip: context.l10n.timelineZoom,
                          onPressed: () => _zoom(.8),
                          icon: const Icon(Icons.add),
                        ),
                      ],
                    ),
                  ],
                );
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 8, 6),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(child: widget.playbackControls),
                              if (!narrow) ...[
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  child: AppText.label(
                                    context.l10n.displayPlaybackRange,
                                  ),
                                ),
                                fits,
                              ],
                              AppIconButton(
                                tooltip: context.l10n.addSceneMenuAction,
                                onPressed: widget.onAdd,
                                icon: const Icon(Icons.add_box_outlined),
                              ),
                            ],
                          ),
                          if (narrow)
                            SizedBox(
                              width: double.infinity,
                              child: Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  AppText(
                                    context.l10n.displayPlaybackRange,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium,
                                  ),
                                  if (available >= 600) fits else scopeMenu,
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: colors.outlineVariant),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      child: narrow
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (widget.rangeControls != null)
                                  widget.rangeControls!,
                                Align(
                                  alignment: AlignmentDirectional.centerEnd,
                                  child: navigation,
                                ),
                              ],
                            )
                          : Row(
                              children: [
                                if (widget.rangeControls != null)
                                  Expanded(child: widget.rangeControls!)
                                else
                                  const Spacer(),
                                navigation,
                              ],
                            ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
