import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/rendering/timeline.dart';
import '../../domain/preview_range.dart';

/// Validation reasons stay language independent; the view selects wording.
enum PreviewEndpointError { invalidTime, endBeforeStart }

class PreviewRangeState {
  const PreviewRangeState(this.range, this.before, this.after, {this.error});
  final PreviewRange range;
  final double before, after;
  final String? error;
}

/// Temporary playback draft only. Controllers and slider zoom stay in the view.
class PreviewRangeCubit extends Cubit<PreviewRangeState> {
  PreviewRangeCubit({
    required this.plan,
    required this.sceneIndex,
    required Set<String> selection,
    required PreviewRange initial,
    this.resolveMargins,
  }) : selection = Set.unmodifiable(selection),
       super(PreviewRangeState(initial, initial.before, initial.after));

  final ProjectPlan plan;
  final int sceneIndex;
  final Set<String> selection;
  final PreviewRange Function(double before, double after)? resolveMargins;

  bool _validTime(double? value) =>
      value != null &&
      value.isFinite &&
      value >= 0 &&
      value <= plan.duration + .005 + 1e-9;

  PreviewEndpointError? validateEndpoint(
    String? text, {
    required bool isStart,
    required String startText,
  }) {
    final value = double.tryParse(text ?? '');
    if (!_validTime(value)) return PreviewEndpointError.invalidTime;
    final start = double.tryParse(startText);
    if (!isStart &&
        start != null &&
        start.isFinite &&
        start >= 0 &&
        value! - start < .1 - 1e-9) {
      return PreviewEndpointError.endBeforeStart;
    }
    return null;
  }

  bool typed(String startText, String endText) {
    if (isClosed) return false;
    final a = double.tryParse(startText), b = double.tryParse(endText);
    if (a == null ||
        b == null ||
        !a.isFinite ||
        !b.isFinite ||
        a < 0 ||
        b > plan.duration + .005 + 1e-9 ||
        b - a < .1 - 1e-9) {
      return false;
    }
    change(state.range.copyWith(start: a, end: b).bounded(plan.duration));
    return true;
  }

  bool slide(double start, double end) {
    if (isClosed) return false;
    if (end - start < .1 - 1e-9) return false;
    change(state.range.copyWith(start: start, end: end));
    return true;
  }

  void change(PreviewRange range) {
    if (!isClosed) emit(PreviewRangeState(range, state.before, state.after));
  }

  void loop(bool value) {
    if (!isClosed) {
      emit(
        PreviewRangeState(
          state.range.copyWith(loop: value),
          state.before,
          state.after,
          error: state.error,
        ),
      );
    }
  }

  void margins({double? before, double? after}) {
    if (isClosed) return;
    final lead = before ?? state.before, tail = after ?? state.after;
    try {
      final next =
          resolveMargins?.call(lead, tail) ??
          PreviewRange.selected(
            plan,
            sceneIndex,
            selection,
            before: lead,
            after: tail,
            loop: state.range.loop,
          );
      emit(PreviewRangeState(next, lead, tail));
    } on FormatException catch (error) {
      emit(PreviewRangeState(state.range, lead, tail, error: error.message));
    }
  }

  PreviewRange? finish() => !isClosed && state.error == null
      ? state.range.bounded(plan.duration)
      : null;
}
