part of 'output_draft_cubit.dart';

class OutputDraftState {
  const OutputDraftState({
    this.draft,
    this.busy = false,
    this.completed = 0,
    this.error,
  });
  final OutputVariant? draft;
  final bool busy;
  final int completed;
  final String? error;
}
