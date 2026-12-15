import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../drawing/presentation/element_editor/drawing_element_editor.dart';
import '../../../../layers/domain/layer_operations.dart';
import '../../../../layers/presentation/layer_panel/layer_reveal_intent.dart';
import '../../../domain/document/editor_cubit.dart';
import '../editor_session.dart';

final class SelectionActions {
  SelectionActions(this._window);

  final EditorSession _window;

  Future<void> editSelectedShape() async {
    final selected = _window.editor.state.scene.graphics
        .where(
          (g) =>
              _window.editor.state.selection.contains(g.id) &&
              !g.locked &&
              g.visible,
        )
        .toList();
    if (selected.length != 1) return;
    final graphic = selected.single;
    final sceneId = _window.editor.state.scene.id;
    final edited = await showDrawingElementEditor(_window.context, graphic);
    if (!_window.mounted ||
        edited == null ||
        _window.editor.state.scene.id != sceneId) {
      return;
    }
    final current = _window.editor.state.scene.graphics
        .where((g) => g.id == graphic.id)
        .firstOrNull;
    if (!identical(current, graphic)) return;
    if (!identical(edited, graphic)) _window.editor.updateGraphic(edited);
  }

  void selectAllWithoutReveal() {
    _window.layerReveal.clear();
    _window.editor.selectAll();
  }

  void selectOnBoard(String? id, {bool additive = false}) {
    _window.editor.select(id, additive: additive);
    if (id == null || !_window.editor.state.selection.contains(id)) {
      _window.layerReveal.clear();
    } else {
      _window.layerReveal.select(
        _window.editor.state.scene.id,
        id,
        LayerSelectionSource.canvas,
      );
    }
  }

  void showSelectedInLayers() {
    final state = _window.editor.state;
    final active = _window.layerReveal.target;
    final id =
        active?.sceneId == state.scene.id &&
            state.selection.contains(active?.graphicId)
        ? active!.graphicId
        : state.scene.graphics
              .where((g) => state.selection.contains(g.id))
              .firstOrNull
              ?.id;
    if (id == null) return;
    _window.layerReveal.select(
      state.scene.id,
      id,
      LayerSelectionSource.explicit,
    );
    if (MediaQuery.sizeOf(_window.context).width >= 1100) {
      _window.updateView(() => _window.showActions = true);
    } else {
      _window.scaffoldKey.currentState?.openEndDrawer();
    }
  }

  void zoom(double factor) {
    _window.transform.value = _window.transform.value.clone()
      ..scaleByDouble(factor, factor, 1, 1);
  }

  void zoomToSelection(EditorState s) {
    final selected = s.scene.graphics
        .where((g) => s.selection.contains(g.id))
        .toList();
    if (selected.isEmpty) return;
    final bounds = selected
        .map((g) => g.rect)
        .reduce((a, b) => a.expandToInclude(b));
    final scale =
        (math.min(
                  _window.boardDisplay.width /
                      (bounds.width * _window.boardFit),
                  _window.boardDisplay.height /
                      (bounds.height * _window.boardFit),
                ) *
                .8)
            .clamp(.2, 8.0);
    _window.transform.value = Matrix4.identity()
      ..translateByDouble(
        _window.boardDisplay.width / 2 -
            bounds.center.dx * _window.boardFit * scale,
        _window.boardDisplay.height / 2 -
            bounds.center.dy * _window.boardFit * scale,
        0,
        1,
      )
      ..scaleByDouble(scale, scale, 1, 1);
  }

  void reorderSelected(bool top) => _window.editor.moveLayers(
    _window.editor.state.selection,
    top ? LayerPlacement.last : LayerPlacement.first,
  );
}
