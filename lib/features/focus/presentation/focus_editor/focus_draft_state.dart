part of 'focus_draft_cubit.dart';

class FocusDraftState {
  const FocusDraftState(this.effect, this.moves, this.plan, this.error);
  final FocusEffect effect;
  final List<CameraMove> moves;
  final ScenePlan? plan;
  final String? error;
}
