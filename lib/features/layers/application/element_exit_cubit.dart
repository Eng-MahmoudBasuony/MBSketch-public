import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../application/editor_cubit.dart';
import '../../../domain/element_exit.dart';
import '../../../domain/project.dart';
import '../../../engine/timeline.dart';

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

/// Owns a temporary draft; borrows the document and its artwork store.
class ElementExitCubit extends Cubit<ElementExitDraftState> {
  ElementExitCubit(this.editor, Set<String> targets)
    : source = editor.state.scene,
      sourceProject = editor.state.project,
      revision = editor.state.revision,
      epoch = editor.documentEpoch,
      ids = Set.unmodifiable(targets),
      super(const ElementExitDraftState()) {
    final selected = source.graphics.where(
      (g) => ids.contains(g.id) && !g.locked,
    );
    final initial = selected.isEmpty
        ? null
        : ElementExitSettings.of(selected.first);
    if (initial != null) {
      emit(
        ElementExitDraftState(
          enabled: true,
          hold: initial.hold,
          duration: initial.duration,
          motion: initial.motion,
          direction: initial.direction,
        ),
      );
    }
  }
  final EditorCubit editor;
  final Scene source;
  final DoodleProject sourceProject;
  final int revision, epoch;
  final Set<String> ids;
  int _generation = 0;
  bool get current =>
      !editor.isClosed &&
      identical(sourceProject, editor.state.project) &&
      identical(source, editor.state.scene) &&
      epoch == editor.documentEpoch &&
      revision == editor.state.revision;
  void update({
    bool? holdInputValid,
    bool? durationInputValid,
    bool? enabled,
    double? hold,
    double? duration,
    ExitMotion? motion,
    ExitDirection? direction,
  }) {
    if (isClosed) return;
    if ((enabled ?? state.enabled) == state.enabled &&
        (hold ?? state.hold) == state.hold &&
        (duration ?? state.duration) == state.duration &&
        (motion ?? state.motion) == state.motion &&
        (direction ?? state.direction) == state.direction &&
        (holdInputValid ?? state.holdInputValid) == state.holdInputValid &&
        (durationInputValid ?? state.durationInputValid) ==
            state.durationInputValid) {
      return;
    }
    _generation++;
    emit(
      ElementExitDraftState(
        enabled: enabled ?? state.enabled,
        hold: hold ?? state.hold,
        duration: duration ?? state.duration,
        motion: motion ?? state.motion,
        direction: direction ?? state.direction,
        holdInputValid: holdInputValid ?? state.holdInputValid,
        durationInputValid: durationInputValid ?? state.durationInputValid,
      ),
    );
  }

  Scene get draft => source.copyWith(
    graphics: [
      for (final g in source.graphics)
        ids.contains(g.id) && !g.locked
            ? ElementExitSettings.apply(g, state.settings)
            : g,
    ],
  );
  bool get exceedsScene {
    final plan =
        state.preview ??
        editor.state.plan?.segments
            .where((s) => s.plan.scene.id == source.id)
            .firstOrNull
            ?.plan;
    if (plan == null || !state.enabled || !state.valid) return false;
    return plan.graphics
        .where((g) => ids.contains(g.graphic.id) && !g.graphic.locked)
        .any(
          (g) =>
              g.start + g.duration + state.hold + state.duration >
              plan.duration,
        );
  }

  ElementExitDraftState _status({
    ScenePlan? preview,
    bool preparing = false,
    bool failed = false,
  }) => ElementExitDraftState(
    enabled: state.enabled,
    hold: state.hold,
    duration: state.duration,
    motion: state.motion,
    direction: state.direction,
    preview: preview,
    preparing: preparing,
    failed: failed,
    holdInputValid: state.holdInputValid,
    durationInputValid: state.durationInputValid,
  );
  Future<void> prepare() async {
    if (isClosed || !state.valid || !current) return;
    if (state.preview != null || state.preparing) return;
    final token = ++_generation;
    final scene = draft;
    emit(_status(preparing: true));
    try {
      final plan = await ScenePlan.build(
        scene,
        sourceProject.settings,
        editor.artworks,
        previous: editor.state.plan?.segments
            .where((s) => s.plan.scene.id == source.id)
            .firstOrNull
            ?.plan,
        isCurrent: () => !isClosed && token == _generation && current,
      );
      if (!isClosed && token == _generation) emit(_status(preview: plan));
    } on PlanBuildCancelled {
      if (!isClosed && token == _generation) emit(_status(failed: true));
    } catch (_) {
      if (!isClosed && token == _generation) emit(_status(failed: true));
    }
  }

  bool apply() {
    if (isClosed || !current || !state.valid || editor.state.busy) return false;
    editor.setElementExit(ids, state.settings);
    return true;
  }

  @override
  Future<void> close() {
    _generation++;
    return super.close();
  }
}
