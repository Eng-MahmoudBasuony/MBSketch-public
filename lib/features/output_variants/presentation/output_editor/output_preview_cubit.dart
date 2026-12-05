import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/output_variant.dart';
import '../../../../core/rendering/timeline.dart';
import 'output_draft_cubit.dart';

class OutputPreviewState {
  const OutputPreviewState({this.variant, this.plan, this.reviewed = false});
  final OutputVariant? variant;
  final Future<ProjectPlan>? plan;
  final bool reviewed;
}

/// Borrows the draft and renderer. Plans each new immutable draft once, even
/// when progress or layout rebuilds. The preview never writes the document.
class OutputPreviewCubit extends Cubit<OutputPreviewState> {
  OutputPreviewCubit(OutputDraftCubit draft, this.prepare)
    : super(const OutputPreviewState()) {
    _update(draft.state);
    _subscription = draft.stream.listen(_update);
  }
  final Future<ProjectPlan> Function(OutputVariant) prepare;
  late final StreamSubscription<OutputDraftState> _subscription;
  void _update(OutputDraftState draft) {
    if (isClosed || identical(draft.draft, state.variant)) return;
    final variant = draft.draft;
    final plan = variant == null ? null : Future.sync(() => prepare(variant));
    // The renderer's FutureBuilder still receives the original failure. Observe
    // it here too when the preview route disappears before its first build.
    if (plan != null) {
      unawaited(plan.then<void>((_) {}, onError: (Object _) {}));
    }
    emit(OutputPreviewState(variant: variant, plan: plan));
  }

  void review(bool reviewed) {
    if (!isClosed && state.variant != null) {
      emit(
        OutputPreviewState(
          variant: state.variant,
          plan: state.plan,
          reviewed: reviewed,
        ),
      );
    }
  }

  @override
  Future<void> close() async {
    await _subscription.cancel();
    return super.close();
  }
}
