import 'dart:math' as math;

import 'package:flutter_bloc/flutter_bloc.dart';

part 'timeline_view_state.dart';

/// Display seconds only. No content, playback range or undo state lives here.
enum TimelineFit { project, scene, selection, manual }

class TimelineViewCubit extends Cubit<TimelineViewState> {
  TimelineViewCubit() : super(const TimelineViewState());
  void configure(double duration) {
    final total = math.max(.1, duration);
    if (total == state.total) return;
    final span = state.fit == TimelineFit.project
        ? total
        : math.min(state.span, total);
    emit(
      state.copyWith(
        total: total,
        span: span,
        start: state.start.clamp(0, math.max(0, total - span)).toDouble(),
      ),
    );
  }

  void fit(TimelineFit mode, double start, double end) {
    if (!start.isFinite || !end.isFinite) return;
    final padding = mode == TimelineFit.project
        ? 0.0
        : math.max(.25, (end - start) * .1);
    final span = (end - start + padding * 2)
        .clamp(.5, math.max(.5, state.total))
        .toDouble();
    emit(
      state.copyWith(
        fit: mode,
        span: math.min(span, state.total),
        start: (start - padding)
            .clamp(0, math.max(0, state.total - span))
            .toDouble(),
      ),
    );
  }

  void pan(double start) => emit(
    state.copyWith(
      fit: TimelineFit.manual,
      start: start.clamp(0, math.max(0, state.total - state.span)).toDouble(),
    ),
  );
  void zoom(double factor, {double? anchor, double fraction = .5}) {
    final f = fraction.clamp(0.0, 1.0);
    final point = anchor ?? state.start + state.span * f;
    final span = (state.span * factor)
        .clamp(math.min(.5, state.total), state.total)
        .toDouble();
    emit(
      state.copyWith(
        fit: TimelineFit.manual,
        span: span,
        start: (point - span * f)
            .clamp(0, math.max(0, state.total - span))
            .toDouble(),
      ),
    );
  }
}
