part of 'layer_move_cubit.dart';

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
