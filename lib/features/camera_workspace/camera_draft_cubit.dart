import 'dart:ui';
import 'dart:convert';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/project.dart';
import '../../application/camera_edit_validation.dart';
import '../../engine/timeline.dart';
import '../focus/focus_effect.dart';
import '../focus/focus_targets.dart';

enum CameraCreationMode { focus, free }

class CameraDraftState {
  const CameraDraftState({
    required this.move,
    this.focus,
    this.endFrame = true,
    this.error,
  });
  final CameraMove move;
  final FocusEffect? focus;
  final bool endFrame;
  final String? error;
  CameraCreationMode get mode =>
      focus == null ? CameraCreationMode.free : CameraCreationMode.focus;
}

/// Owns an uncommitted camera edit; compiled artwork and document history are borrowed.
class CameraDraftCubit extends Cubit<CameraDraftState> {
  CameraDraftCubit({
    required this.scene,
    required this.settings,
    required this.sourcePlan,
    required List<String> targets,
    CameraMove? original,
    FocusEffect? focus,
    double start = 0,
  }) : targets = List.unmodifiable(targets),
       originalId = original?.id,
       originalFocusId =
           focus != null &&
               scene.cameras.any((c) => FocusEffect.of(c)?.id == focus.id)
           ? focus.id
           : (original == null ? null : FocusEffect.of(original)?.id),
       super(
         CameraDraftState(
           move:
               original ??
               CameraMove(
                 start: start,
                 end: start + 2,
                 fromX: settings.size.width / 2,
                 fromY: settings.size.height / 2,
                 toX: settings.size.width / 2,
                 toY: settings.size.height / 2,
               ),
           focus: focus ?? (original == null ? null : FocusEffect.of(original)),
         ),
       ) {
    _update(state.move, state.focus);
  }
  final Scene scene;
  final ProjectSettings settings;
  final ScenePlan sourcePlan;
  final List<String> targets;
  final String? originalId, originalFocusId;
  Scene get withoutOriginal => scene.copyWith(
    cameras: scene.cameras
        .where(
          (c) => originalFocusId != null
              ? FocusEffect.of(c)?.id != originalFocusId
              : c.id != originalId,
        )
        .toList(),
  );
  List<CameraMove> _compiled(FocusEffect effect) {
    final saved = scene.cameras
        .map(FocusEffect.of)
        .whereType<FocusEffect>()
        .where((f) => f.id == effect.id)
        .firstOrNull;
    if (saved != null && effect.sameSettings(saved)) {
      if (saved.enabled == effect.enabled) {
        return scene.cameras
            .where((c) => FocusEffect.of(c)?.id == effect.id)
            .toList();
      }
      return FocusEffect.setEnabled(
        scene,
        effect.id,
        effect.enabled,
      ).where((c) => FocusEffect.of(c)?.id == effect.id).toList();
    }
    return effect.compile(withoutOriginal, settings).map((move) {
      final prior = scene.cameras
          .where(
            (c) =>
                FocusEffect.of(c)?.id == effect.id &&
                c.sourceJson['FlutterFocusRole'] ==
                    move.sourceJson['FlutterFocusRole'],
          )
          .firstOrNull;
      return prior == null
          ? move
          : CameraMove.fromJson({
              ...prior.toJson(),
              ...move.toJson(),
              'FlutterId': prior.id,
            });
    }).toList();
  }

  void _update(CameraMove move, FocusEffect? effect) {
    try {
      if (effect != null) {
        final moves = _compiled(effect);
        emit(
          CameraDraftState(
            move: moves.first,
            focus: FocusEffect.of(moves.first),
            endFrame: state.endFrame,
          ),
        );
      } else {
        final numbers = [
          move.start,
          move.end,
          move.fromX,
          move.fromY,
          move.toX,
          move.toY,
          move.fromZoom,
          move.toZoom,
        ];
        if (!numbers.every((n) => n.isFinite) ||
            move.fromZoom < .01 ||
            move.toZoom < .01) {
          throw const FormatException('Enter a valid time.');
        }
        validateCameraEdit(move.toJson(), withoutOriginal);
        emit(CameraDraftState(move: move, endFrame: state.endFrame));
      }
    } on FormatException catch (e) {
      emit(
        CameraDraftState(
          move: move,
          focus: effect,
          endFrame: state.endFrame,
          error: e.message,
        ),
      );
    }
  }

  void selectFrame(bool end) => emit(
    CameraDraftState(
      move: state.move,
      focus: state.focus,
      endFrame: end,
      error: state.error,
    ),
  );
  void mode(CameraCreationMode mode) {
    if (mode == state.mode) return;
    if (mode == CameraCreationMode.focus) {
      _update(
        state.move,
        FocusEffect.selection(
          id: newId(),
          targetIds: targets,
          start: state.move.start,
        ),
      );
    } else {
      _update(
        CameraMove.fromJson(
          {...state.move.toJson()}
            ..remove(FocusEffect.key)
            ..remove('FlutterFocusRole'),
        ),
        null,
      );
    }
  }

  void timing({
    double? start,
    double? duration,
    double? hold,
    double? returnDuration,
    bool? returning,
  }) {
    final f = state.focus;
    if (f != null) {
      _update(
        state.move,
        f.copyWith(
          start: start,
          transition: duration,
          hold: hold,
          returnDuration: returnDuration ?? f.returnDuration,
          returnToStart: returning,
        ),
      );
    } else {
      final m = state.move;
      final nextStart = start ?? m.start;
      _update(
        CameraMove.fromJson({
          ...m.toJson(),
          'StartTime': nextStart,
          'EndTime': nextStart + (duration ?? m.end - m.start),
        }),
        null,
      );
    }
  }

  void easing(CameraEase ease) => _update(
    CameraMove.fromJson({...state.move.toJson(), 'Easing': ease.index}),
    state.focus,
  );
  void padding(double value) {
    final f = state.focus;
    if (f != null) {
      _update(
        state.move,
        f.copyWith(
          padding: value,
          framing: f.framing?.withPadding(value, settings.size),
        ),
      );
    }
  }

  void enabled(bool value) {
    final f = state.focus;
    if (f != null) _update(state.move, f.copyWith(enabled: value));
  }

  void coordinates({
    double? fromX,
    double? fromY,
    double? fromZoom,
    double? toX,
    double? toY,
    double? toZoom,
  }) {
    final m = state.move;
    _update(
      CameraMove.fromJson({
        ...m.toJson(),
        'StartFocusX': fromX ?? m.fromX,
        'StartFocusY': fromY ?? m.fromY,
        'StartZoom': fromZoom ?? m.fromZoom,
        'EndFocusX': toX ?? m.toX,
        'EndFocusY': toY ?? m.toY,
        'EndZoom': toZoom ?? m.toZoom,
      }),
      state.focus,
    );
  }

  void frame(Offset center, double zoom) {
    final f = state.focus;
    if (f != null) {
      if (!state.endFrame) return;
      _update(
        state.move,
        f.copyWith(framing: FocusFraming(center, zoom, f.padding)),
      );
    } else {
      final end = state.endFrame;
      _update(
        CameraMove.fromJson({
          ...state.move.toJson(),
          end ? 'EndFocusX' : 'StartFocusX': center.dx,
          end ? 'EndFocusY' : 'StartFocusY': center.dy,
          end ? 'EndZoom' : 'StartZoom': zoom,
        }),
        null,
      );
    }
  }

  void refreshFraming() {
    final f = state.focus;
    if (f == null) return;
    try {
      frame(
        FocusTargets(scene, f.targetIds).bounds.center,
        FocusFraming.capture(
          FocusTargets(scene, f.targetIds).bounds,
          settings.size,
          f.padding,
        ).zoom,
      );
    } on FormatException catch (e) {
      emit(
        CameraDraftState(
          move: state.move,
          focus: f,
          endFrame: state.endFrame,
          error: e.message,
        ),
      );
    }
  }

  Scene? result({bool remove = false}) {
    if (remove) return withoutOriginal;
    if (state.error != null) return null;
    final moves = state.focus == null ? [state.move] : _compiled(state.focus!);
    // Keep the original slot where possible so equal-start camera precedence is stable.
    final result = <CameraMove>[];
    var inserted = false;
    for (final c in scene.cameras) {
      final matches = originalFocusId != null
          ? FocusEffect.of(c)?.id == originalFocusId
          : c.id == originalId;
      if (matches) {
        if (!inserted) {
          result.addAll(moves);
          inserted = true;
        }
      } else {
        result.add(c);
      }
    }
    if (!inserted) result.addAll(moves);
    if (jsonEncode(result.map((c) => c.toJson()).toList()) ==
        jsonEncode(scene.cameras.map((c) => c.toJson()).toList())) {
      return scene;
    }
    return scene.copyWith(cameras: result);
  }

  ScenePlan previewPlan() {
    final scene = result() ?? this.scene;
    final end = state.focus?.end ?? state.move.end;
    return ScenePlan(
      scene,
      sourcePlan.graphics,
      sourcePlan.duration > end ? sourcePlan.duration : end,
      orderedGraphics: sourcePlan.paintOrder,
    );
  }
}
