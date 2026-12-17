import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'widgets/timeline_toolbar.dart';

import '../../../../core/rendering/timeline.dart';
import 'timeline_view_cubit.dart';
import 'widgets/timeline_panel_layout.dart';

part 'timeline_viewport_binding.dart';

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

class _TimelinePanelState extends State<TimelinePanel>
    with _TimelineViewportBinding {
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
            builder: (context, state) => TimelineToolbar(
              playbackControls: widget.playbackControls,
              rangeControls: widget.rangeControls,
              onAdd: widget.onAdd,
              active: widget.playbackFit ?? state.fit,
              allowSelection:
                  widget.onScopeChanged != null ||
                  widget.selectionRange != null,
              state: state,
              onChoose: _choose,
              onZoom: _zoom,
              showPlayhead: () {
                final time = widget.currentTime();
                if (time < state.start || time > state.end) {
                  view.pan(time - state.span * .5);
                }
              },
            ),
          ),
        ),
      ),
    );
  }
}
