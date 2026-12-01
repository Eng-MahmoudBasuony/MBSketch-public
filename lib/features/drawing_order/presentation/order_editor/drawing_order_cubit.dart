import 'dart:async';
import 'dart:ui';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/drawing_order_policy.dart';
import '../../../../core/rendering/graphic_transform.dart';
import '../../domain/drawing_order_context.dart';

export '../../domain/drawing_order_policy.dart';

part 'drawing_order_state.dart';

class DrawingOrderCubit extends Cubit<DrawingOrderState> {
  DrawingOrderCubit(this._editor) : super(const DrawingOrderState());
  final DrawingOrderContext _editor;
  StreamSubscription<DrawingOrderSnapshot>? _subscription;
  Future<void> _subscriptionCleanup = Future<void>.value();
  int _session = 0;
  int? _epoch;
  bool _closing = false;

  void begin(DrawingOrderScope scope) {
    if (isClosed || _closing || _editor.isClosed) return;
    _stopSubscription();
    final DrawingOrderSpec spec;
    try {
      spec = DrawingOrderSpec.fromGraphics(
        _editor.orderScene.graphics,
        scope: scope,
        selection: _editor.orderSelection,
      );
    } on ArgumentError {
      emit(
        const DrawingOrderState(
          validationError: 'Drawing order contains duplicate elements.',
        ),
      );
      return;
    }
    _epoch = _editor.documentEpoch;
    final session = _session;
    // New broadcast listeners receive only future events. Old queued callbacks
    // cannot invalidate a newly begun session on the restored scene.
    _subscription = _editor.orderChanges.listen((snapshot) {
      if (session != _session || _closing || !state.active) return;
      if (snapshot.orderScene.id != state.sceneId ||
          !state.spec!.isCompatible(snapshot.orderScene.graphics)) {
        _invalidate();
      } else {
        validate();
      }
    });
    emit(
      DrawingOrderState(
        sceneId: _editor.orderScene.id,
        documentEpoch: _epoch,
        spec: spec,
      ),
    );
  }

  /// Synchronous guard is also used immediately before preview/apply, so a
  /// stream-delivery delay cannot permit an old draft to overwrite newer order.
  bool validate() {
    if (!state.active || isClosed || _closing) return false;
    final valid =
        !_editor.isClosed &&
        _epoch == _editor.documentEpoch &&
        state.sceneId == _editor.orderScene.id &&
        state.spec!.isCompatible(_editor.orderScene.graphics);
    if (!valid) _invalidate();
    return valid;
  }

  void _invalidate() {
    _stopSubscription();
    emit(
      DrawingOrderState(
        sceneId: state.sceneId,
        documentEpoch: _epoch,
        spec: state.spec,
        choices: state.choices,
        stale: true,
      ),
    );
  }

  void choose(String graphicId) {
    if (!validate()) return;
    final unit = state.spec!.unitFor(graphicId);
    if (unit == null || state.choices.any((id) => unit.contains(id))) return;
    _update([...state.choices, graphicId]);
  }

  /// Canvas interaction targets the topmost remaining eligible unit. Ordinary
  /// selection keeps its existing hit testing; layer cards still use choose.
  void chooseAt(Offset point) {
    if (!validate()) return;
    final remaining = state.remainingIds;
    for (final graphic in _editor.orderScene.graphics.reversed) {
      if (remaining.contains(graphic.id) && graphicContains(graphic, point)) {
        choose(graphic.id);
        return;
      }
    }
  }

  void undoChoice() {
    if (validate() && state.canUndo) {
      _update(state.choices.sublist(0, state.choices.length - 1));
    }
  }

  void reset() {
    if (validate()) _update(const []);
  }

  void setPreviewing(bool previewing) {
    if (validate()) _update(state.choices, previewing: previewing);
  }

  void _update(List<String> choices, {bool previewing = false}) => emit(
    DrawingOrderState(
      sceneId: state.sceneId,
      documentEpoch: _epoch,
      spec: state.spec,
      choices: List.unmodifiable(choices),
      previewing: previewing,
    ),
  );

  void _stopSubscription() {
    _session++;
    final previous = _subscription;
    _subscription = null;
    if (previous != null) {
      _subscriptionCleanup = Future.wait<void>([
        _subscriptionCleanup,
        previous.cancel(),
      ]).then((_) {});
    }
  }

  void cancel() {
    _stopSubscription();
    if (!isClosed && !_closing) emit(const DrawingOrderState());
  }

  @override
  Future<void> close() async {
    _closing = true;
    _stopSubscription();
    await _subscriptionCleanup;
    await super.close();
  }
}
