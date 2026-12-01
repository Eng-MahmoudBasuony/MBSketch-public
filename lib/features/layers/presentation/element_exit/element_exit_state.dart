part of 'element_exit_cubit.dart';

class ElementExitDraftState {
  const ElementExitDraftState({
    this.enabled = false,
    this.hold = ElementExitSettings.defaultHold,
    this.duration = ElementExitSettings.defaultDuration,
    this.motion = ExitMotion.fade,
    this.direction = ExitDirection.right,
    this.preview,
    this.preparing = false,
    this.failed = false,
    this.holdInputValid = true,
    this.durationInputValid = true,
  });
  final bool enabled, preparing, failed;
  final bool holdInputValid, durationInputValid;
  final double hold, duration;
  final ExitMotion motion;
  final ExitDirection direction;
  final ScenePlan? preview;
  ElementExitSettings? get settings => enabled
      ? ElementExitSettings(
          hold: hold,
          duration: duration,
          motion: motion,
          direction: direction,
        )
      : null;
  bool get valid =>
      !enabled || holdInputValid && durationInputValid && settings!.isValid;
}
