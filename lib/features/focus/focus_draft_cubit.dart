import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/project.dart';
import '../../engine/timeline.dart';
import 'focus_effect.dart';
import 'focus_targets.dart';

class FocusDraftState {
  const FocusDraftState(this.effect, this.moves, this.plan, this.error);
  final FocusEffect effect;
  final List<CameraMove> moves;
  final ScenePlan? plan;
  final String? error;
}

/// Owns only an unsaved draft. Already compiled artwork is shared, never owned
/// or reloaded here. Clock frames do not emit states or rebuild the controls.
class FocusDraftCubit extends Cubit<FocusDraftState> {
  FocusDraftCubit(
    this.scene,
    this.settings,
    this.sourcePlan,
    FocusEffect effect,
  ) : super(FocusDraftState(effect, const [], null, null)) {
    update(effect);
  }
  final Scene scene;
  final ProjectSettings settings;
  final ScenePlan? sourcePlan;
  void refreshFraming() {
    try {
      final effect = state.effect;
      final targets = FocusTargets(scene, effect.targetIds);
      final frame = FocusFraming.capture(
        targets.bounds,
        settings.size,
        effect.padding,
      );
      update(effect.copyWith(framing: frame));
    } on FormatException catch (e) {
      // Keep the playable captured draft if refresh cannot resolve any targets.
      emit(FocusDraftState(state.effect, state.moves, state.plan, e.message));
    }
  }

  void update(FocusEffect effect) {
    try {
      final saved = scene.cameras
          .map(FocusEffect.of)
          .whereType<FocusEffect>()
          .where((f) => f.id == effect.id)
          .firstOrNull;
      // A plain enable/disable keeps captured framing, track identity and timing.
      // Changing framing/timing explicitly compiles a new snapshot.
      final moves = List<CameraMove>.unmodifiable(
        saved != null && effect.sameSettings(saved)
            ? FocusEffect.setEnabled(
                scene,
                effect.id,
                effect.enabled,
              ).where((c) => FocusEffect.of(c)?.id == effect.id)
            : effect.compile(scene, settings),
      );
      final draft = scene.copyWith(
        cameras: [...FocusEffect.remove(scene, effect.id), ...moves],
      );
      emit(
        FocusDraftState(
          FocusEffect.of(moves.first)!,
          moves,
          sourcePlan == null
              ? null
              : ScenePlan(
                  draft,
                  sourcePlan!.graphics,
                  effect.end,
                  orderedGraphics: sourcePlan!.paintOrder,
                ),
          null,
        ),
      );
    } on FormatException catch (e) {
      emit(FocusDraftState(effect, const [], null, e.message));
    }
  }
}
