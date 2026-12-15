import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../core/rendering/graphic_transform.dart';
import '../../../../../core/rendering/snapping.dart';
import '../../../../layers/presentation/layer_panel/layer_reveal_intent.dart';
import '../../../domain/document/editor_cubit.dart';

/// Owns transient pointer state. Document history stays with the editor;
/// the window owns the transform, snap accumulator and repaint lifecycle.
class BoardGestureController {
  BoardGestureController({
    required this.editor,
    required this.layerReveal,
    required this.transform,
    required this.selectionDrag,
    required this.selectOnBoard,
    required this.onGuidesChanged,
  });
  final EditorCubit editor;
  final LayerRevealIntent layerReveal;
  final TransformationController transform;
  final SelectionDrag selectionDrag;
  final ValueChanged<String?> selectOnBoard;
  final VoidCallback onGuidesChanged;
  bool dragging = false;
  double? guideX, guideY;
  bool _resize = false, _rotating = false;
  Size? _boardGestureViewport;
  bool _boardGestureInterrupted = false;
  ResizeHandle? _activeResizeHandle;
  Offset? _rotationCenter;
  double? _rotationPointerAngle;

  void start(
    DragStartDetails d, {
    required EditorState state,
    required Size viewport,
    required double fit,
    required bool moveOnly,
  }) {
    layerReveal.gesture(true);
    _boardGestureViewport = viewport;
    _boardGestureInterrupted = false;
    selectionDrag.reset();
    final point = d.localPosition / fit;
    final selected = state.scene.graphics
        .where((g) => state.selection.contains(g.id) && g.visible && !g.locked)
        .toList();
    final handleScale = fit * transform.value.getMaxScaleOnAxis();
    final handleDistance = 24 / handleScale;

    final rotationHit =
        !moveOnly &&
        selected.length == 1 &&
        (point - graphicRotationHandle(selected.single, handleDistance))
                .distance <
            10 / handleScale;
    if (rotationHit) {
      final graphic = selected.single;
      dragging = true;
      _rotating = true;
      _resize = false;
      _rotationCenter = graphic.rect.center;
      _rotationPointerAngle = math.atan2(
        point.dy - _rotationCenter!.dy,
        point.dx - _rotationCenter!.dx,
      );
      editor.beginGesture();
      return;
    }
    _activeResizeHandle = selected.length == 1
        ? hitResizeHandle(
            selected.single,
            point,
            7 / handleScale,
            moveOnly: moveOnly,
          )
        : null;
    if (_activeResizeHandle != null) {
      dragging = true;
      _resize = true;
      editor.beginGesture();
      return;
    }
    Graphic? hit;
    if (moveOnly) {
      for (final g in selected.reversed) {
        if (graphicContains(g, point, inflate: 10 / handleScale)) {
          hit = g;
          break;
        }
      }
    }
    for (final g in state.scene.graphics.reversed) {
      if (hit != null) break;
      if (g.visible &&
          !g.locked &&
          graphicContains(g, point, inflate: 10 / fit)) {
        hit = g;
        break;
      }
    }
    dragging = hit != null;
    if (hit == null) {
      selectOnBoard(null);
      return;
    }
    if (!state.selection.contains(hit.id)) {
      selectOnBoard(hit.id);
    } else {
      layerReveal.select(state.scene.id, hit.id, LayerSelectionSource.canvas);
    }
    // Single elements resize only from explicit selected handles.
    // Keep the established grouped corner gesture available.
    _resize =
        !moveOnly &&
        selected.length > 1 &&
        state.selection.contains(hit.id) &&
        (point -
                    rotatePoint(
                      hit.rect.bottomRight,
                      hit.rect.center,
                      hit.rotation,
                    ))
                .distance <
            14 / fit;
    editor.beginGesture();
  }

  void update(
    DragUpdateDetails d, {
    required Size viewport,
    required double fit,
    required bool snap,
  }) {
    if (_boardGestureInterrupted) return;
    if (_boardGestureViewport != viewport) {
      _boardGestureInterrupted = true;
      end();
      return;
    }
    if (!dragging) {
      transform.value = transform.value.clone()
        ..translateByDouble(d.delta.dx * fit, d.delta.dy * fit, 0, 1);
      return;
    }
    if (_rotating && _rotationCenter != null) {
      final point = d.localPosition / fit;
      final angle = math.atan2(
        point.dy - _rotationCenter!.dy,
        point.dx - _rotationCenter!.dx,
      );
      var delta = angle - _rotationPointerAngle!;
      if (HardwareKeyboard.instance.isShiftPressed) {
        final current = editor.state.scene.graphics.firstWhere(
          (g) => editor.state.selection.contains(g.id),
        );
        const step = math.pi / 12;
        final snapped = ((current.rotation + delta) / step).round() * step;
        delta = snapped - current.rotation;
      }
      editor.rotateSelection(delta);
      _rotationPointerAngle = angle;
    } else if (_resize) {
      final selected = editor.state.scene.graphics
          .where((g) => editor.state.selection.contains(g.id))
          .toList();
      final delta = selected.length == 1
          ? rotateVector(d.delta / fit, -selected.single.rotation)
          : d.delta / fit;
      if (_activeResizeHandle != null) {
        editor.resizeSelectionFromHandle(
          _activeResizeHandle!,
          delta,
          preserveAspect: HardwareKeyboard.instance.isShiftPressed,
        );
      } else {
        editor.resizeSelection(delta);
      }
    } else {
      final current = editor.state;
      final result = selectionDrag.update(
        current.scene,
        current.selection,
        current.project.settings.size,
        d.delta / fit,
        fit * transform.value.getMaxScaleOnAxis(),
        snapping: snap && !HardwareKeyboard.instance.isAltPressed,
      );
      guideX = result.x;
      guideY = result.y;
      onGuidesChanged();
      editor.moveSelection(result.delta, history: false);
    }
  }

  void end() {
    selectionDrag.reset();
    _activeResizeHandle = null;
    editor.endGesture();
    layerReveal.gesture(false);
    _resize = false;
    _rotating = false;
    dragging = false;
    _rotationCenter = null;
    _rotationPointerAngle = null;

    guideX = null;
    guideY = null;
    onGuidesChanged();
  }
}
