part of 'design_profile_draft_cubit.dart';

class DesignProfileDraftState {
  const DesignProfileDraftState(
    this.profile, {
    this.busy = false,
    this.failed = false,
    this.saving = false,
  });
  final DesignProfile profile;
  final bool busy, failed, saving;
}
