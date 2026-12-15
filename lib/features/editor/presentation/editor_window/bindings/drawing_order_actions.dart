import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart' hide Transition;

import '../../../../../core/rendering/graphic_transform.dart';
import '../../../../drawing_order/presentation/order_editor/drawing_order_cubit.dart';
import '../../../../drawing_order/presentation/order_editor/drawing_order_preview.dart';
import '../../../../drawing_order/presentation/order_editor/widgets/drawing_order_controls.dart';
import '../../../../drawing_order/presentation/order_editor/widgets/drawing_order_overlay.dart';
import '../../../domain/document/editor_cubit.dart';
import '../editor_session.dart';
import 'playback_actions.dart';

final class DrawingOrderActions {
  DrawingOrderActions(this._window, this._playback);

  final EditorSession _window;
  final PlaybackActions _playback;

  void beginDrawingOrder(DrawingOrderScope scope) {
    if (_window.preview || _window.exporting || _window.editor.state.busy) {
      return;
    }
    _window.drawing.cancel();
    _window.drawingOrder.begin(scope);
  }

  void editDrawingOrder(VoidCallback change) {
    _window.previewStart.invalidate();
    if (_window.preview) _playback.stop();
    change();
  }

  void cancelDrawingOrder() {
    _window.previewStart.invalidate();
    if (_window.preview) _playback.stop();
    _window.drawingOrder.cancel();
  }

  void applyDrawingOrder() {
    _window.previewStart.invalidate();
    if (!_window.drawingOrder.validate()) return;
    if (_window.preview) _playback.stop();
    final draft = _window.drawingOrder.state;
    final result = _window.editor.applyDrawingOrder(
      sceneId: draft.sceneId!,
      documentEpoch: draft.documentEpoch!,
      sourceOrder: draft.sourceIds,
      resultOrder: draft.resultIds,
    );
    if (result == DrawingOrderCommitResult.applied ||
        result == DrawingOrderCommitResult.unchanged) {
      _window.drawingOrder.cancel();
    }
  }

  Future<void> previewDrawingOrder() async {
    if (_window.preview) {
      _playback.stop();
      return;
    }
    if (!_window.drawingOrder.validate()) return;
    _window.drawingOrder.setPreviewing(true);
    final request = _window.drawingOrder.state;
    final sourceProject = _window.editor.state.project;
    try {
      final plan = await buildDrawingOrderPreview(
        _window.editor,
        _window.drawingOrder,
      );
      if (!_window.mounted ||
          plan == null ||
          !identical(request, _window.drawingOrder.state)) {
        return;
      }
      await _playback.startPreview(
        sceneOnly: true,
        temporaryPlan: plan,
        temporaryIsCurrent: () =>
            _window.mounted &&
            !_window.drawingOrder.isClosed &&
            identical(request, _window.drawingOrder.state) &&
            _window.drawingOrder.validate() &&
            identical(sourceProject, _window.editor.state.project),
      );
    } finally {
      if (!_window.drawingOrder.isClosed &&
          identical(request, _window.drawingOrder.state)) {
        _window.drawingOrder.setPreviewing(false);
      }
    }
  }

  Widget orderControls(EditorState s) =>
      BlocBuilder<DrawingOrderCubit, DrawingOrderState>(
        bloc: _window.drawingOrder,
        builder: (context, draft) => DrawingOrderControls(
          active: draft.active,
          canStartSelection: s.selection.isNotEmpty,
          canUndo: draft.canUndo,
          remainingCount: draft.remainingCount,
          selectionOnly: draft.scope == DrawingOrderScope.selection,
          previewBusy: draft.previewing || s.busy || _window.exporting,
          previewing: _window.preview,
          errorKey: draft.errorKey,
          onStartScene: () => beginDrawingOrder(DrawingOrderScope.scene),
          onStartSelection: () =>
              beginDrawingOrder(DrawingOrderScope.selection),
          onUndo: () => editDrawingOrder(_window.drawingOrder.undoChoice),
          onReset: () => editDrawingOrder(_window.drawingOrder.reset),
          onPreview: () => _window.guarded(previewDrawingOrder),
          onCancel: cancelDrawingOrder,
          onApply: applyDrawingOrder,
        ),
      );

  List<DrawingOrderBadge> orderBadges(
    EditorState s,
    double fit,
    Size display,
    DrawingOrderState draft,
  ) {
    final ids = draft.resultIds;
    final positions = {for (var i = 0; i < ids.length; i++) ids[i]: i + 1};
    final eligible = draft.spec!.eligibleIds;
    final chosen = {
      for (final id in draft.choices) ...draft.spec!.unitFor(id)!,
    };
    return [
      for (final g in s.scene.graphics)
        if (g.visible && eligible.contains(g.id))
          DrawingOrderBadge(
            graphicId: g.id,
            name: g.name,
            order: positions[g.id]!,
            anchor: graphicBounds(g).topLeft * fit,
            chosen: chosen.contains(g.id),
          ),
    ];
  }

  Widget orderSurface(
    EditorState s,
    double fit,
    Size display,
    Widget painting,
  ) {
    if (!_window.drawingOrder.state.active || _window.preview) return painting;
    return SizedBox(
      width: display.width,
      height: display.height,
      child: Stack(
        children: [
          painting,
          Positioned.fill(
            child: BlocBuilder<DrawingOrderCubit, DrawingOrderState>(
              bloc: _window.drawingOrder,
              builder: (_, draft) => DrawingOrderOverlay(
                badges: draft.active
                    ? orderBadges(s, fit, display, draft)
                    : const [],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
