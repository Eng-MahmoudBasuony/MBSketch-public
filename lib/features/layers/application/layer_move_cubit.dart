import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../application/editor_cubit.dart';
import '../../../domain/project.dart';
import '../domain/layer_operations.dart';

class LayerMoveState {
  const LayerMoveState({
    this.placement = LayerPlacement.before,
    this.reference,
    this.position = 1,
    this.error,
    this.order,
    this.preview = const [],
  });
  final LayerPlacement placement;
  final String? reference, error;
  final int position;
  final List<String>? order;
  final List<({String id, int position})> preview;
}

/// A small temporary session. Commits through the existing order validator;
/// source identity/order/epoch are checked again at apply, not on every frame.
class LayerMoveCubit extends Cubit<LayerMoveState> {
  LayerMoveCubit(this.editor)
    : scene = editor.state.scene,
      epoch = editor.documentEpoch,
      selected = Set.unmodifiable(
        LayerOperations.expandGroups(
          editor.state.scene.graphics,
          editor.state.selection,
        ),
      ),
      super(const LayerMoveState());
  final EditorCubit editor;
  final Scene scene;
  final int epoch;
  final Set<String> selected;
  int get positionCount => scene.graphics.length - selected.length + 1;
  late final sourceOrder = List<String>.unmodifiable(
    scene.graphics.map((g) => g.id),
  );
  late final byId = Map<String, Graphic>.unmodifiable({
    for (final g in scene.graphics) g.id: g,
  });
  late final references = List<Graphic>.unmodifiable(
    scene.graphics.where((g) => !selected.contains(g.id)),
  );

  void choose(LayerPlacement placement, {String? reference, int? position}) {
    final nextReference = reference ?? state.reference;
    final nextPosition = position ?? state.position;
    if (placement == state.placement &&
        nextReference == state.reference &&
        nextPosition == state.position &&
        state.error == null) {
      return;
    }
    final result = LayerOperations.move(
      scene.graphics,
      selected,
      placement,
      reference: nextReference,
      position: nextPosition,
    );
    final order = result == null ? null : List<String>.unmodifiable(result);
    emit(
      LayerMoveState(
        placement: placement,
        reference: nextReference,
        position: nextPosition,
        order: order,
        preview: List.unmodifiable([
          if (order != null)
            for (var i = 0; i < order.length; i++)
              if (selected.contains(order[i]) || order[i] == nextReference)
                (id: order[i], position: i + 1),
        ]),
      ),
    );
  }

  List<String>? get result => state.order;
  bool apply() {
    final order = result;
    if (order == null) {
      emit(
        LayerMoveState(
          placement: state.placement,
          reference: state.reference,
          position: state.position,
          order: state.order,
          preview: state.preview,
          error: 'Choose a destination.',
        ),
      );
      return false;
    }
    final current = editor.state.scene.graphics;
    if (current.length != scene.graphics.length ||
        [
          for (var i = 0; i < current.length; i++)
            current[i].groupId == scene.graphics[i].groupId,
        ].contains(false)) {
      emit(
        LayerMoveState(
          placement: state.placement,
          reference: state.reference,
          position: state.position,
          order: state.order,
          preview: state.preview,
          error: 'Drawing order changed. Start again.',
        ),
      );
      return false;
    }
    final value = editor.applyDrawingOrder(
      sceneId: scene.id,
      documentEpoch: epoch,
      sourceOrder: sourceOrder,
      resultOrder: order,
    );
    if (value == DrawingOrderCommitResult.applied ||
        value == DrawingOrderCommitResult.unchanged) {
      return true;
    }
    emit(
      LayerMoveState(
        placement: state.placement,
        reference: state.reference,
        position: state.position,
        order: state.order,
        preview: state.preview,
        error: 'Drawing order changed. Start again.',
      ),
    );
    return false;
  }
}
