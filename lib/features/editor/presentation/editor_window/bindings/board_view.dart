import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart' hide Transition;

import '../../../../../core/document/domain/image_element.dart';
import '../../../../../core/document/domain/project.dart';
import '../../../../../core/rendering/graphic_transform.dart';
import '../../../../../core/rendering/renderer.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../../design_system/presentation/theme/mbsketch_themes.dart';
import '../../../../drawing/domain/drawing_geometry.dart';
import '../../../../drawing/domain/sessions/drawing_cubit.dart';
import '../../../../drawing/presentation/drawing_canvas/drawing_surface.dart';
import '../../../../drawing/presentation/drawing_canvas/widgets/drawing_toolbar.dart';
import '../../../domain/document/editor_cubit.dart';
import '../editor_session.dart';
import 'artwork_actions.dart';
import 'camera_actions.dart';
import 'drawing_order_actions.dart';
import 'media_import_actions.dart';
import 'playback_actions.dart';
import 'selection_actions.dart';
import 'board_controls.dart';

final class BoardView {
  BoardView({
    required this._window,
    required this._artwork,
    required this._camera,
    required this._order,
    required this._media,
    required this._playback,
    required this._selection,
  });

  final EditorSession _window;
  final ArtworkActions _artwork;
  final CameraActions _camera;
  final DrawingOrderActions _order;
  final MediaImportActions _media;
  final PlaybackActions _playback;
  final SelectionActions _selection;

  late final _controls = BoardControls(
    window: _window,
    artwork: _artwork,
    camera: _camera,
    order: _order,
    playback: _playback,
    selection: _selection,
  );

  Widget board(EditorState s) => BlocSelector<DrawingCubit, DrawingState, bool>(
    bloc: _window.drawing,
    selector: (state) => state.enabled,
    builder: (_, enabled) => Column(
      children: [
        if (_window.drawingOrder.state.active)
          Padding(
            padding: const EdgeInsets.all(8),
            child: _order.orderControls(s),
          ),
        Expanded(
          child: drawingBoard(
            s,
            enabled &&
                !_window.preview &&
                !s.busy &&
                !_window.drawingOrder.state.active,
          ),
        ),
      ],
    ),
  );

  Widget drawingBoard(EditorState s, bool drawingEnabled) {
    final plan = _window.preview ? _window.previewPlan : s.plan;
    return ColoredBox(
      color: MBSketchThemes.boardSurround(
        Theme.of(_window.context),
        _window.widget.palette,
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, box) {
                if (plan == null) {
                  return const Center(child: AppProgressIndicator());
                }
                final size = plan.project.settings.size;
                final fit = math
                    .min(
                      (box.maxWidth - 40) / size.width,
                      (box.maxHeight - 70) / size.height,
                    )
                    .clamp(.01, 2.0);
                final display = size * fit;
                _window.boardFit = fit;
                _window.boardDisplay = display;
                return GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: _window.preview || drawingEnabled
                      ? null
                      : () {
                          if (_window.drawingOrder.state.active) return;
                          _window.drawing.cancelMoveOnly();
                          _window.selectOnBoard(null);
                        },
                  child: Center(
                    child: InteractiveViewer(
                      transformationController: _window.transform,
                      minScale: .2,
                      maxScale: 8,
                      boundaryMargin: const EdgeInsets.all(600),
                      panEnabled:
                          !drawingEnabled &&
                          (s.selection.isEmpty ||
                              _window.preview ||
                              _window.drawingOrder.state.active),
                      scaleEnabled: !drawingEnabled,
                      child: DrawingSurface(
                        cubit: _window.drawing,
                        sceneId: s.scene.id,
                        boardSize: size,
                        fit: fit,
                        enabled: drawingEnabled,
                        onStroke: (stroke) => _window.editor.add(
                          DrawingGeometry.graphic(
                            stroke,
                            name: context.localizeMessage(
                              drawingToolLabel(stroke.tool),
                            ),
                          ),
                        ),
                        child: GestureDetector(
                          dragStartBehavior: DragStartBehavior.down,
                          onTapUp: _window.preview
                              ? null
                              : (d) {
                                  final point = d.localPosition / fit;
                                  if (_window.drawingOrder.state.active) {
                                    _window.drawingOrder.chooseAt(point);
                                    return;
                                  }
                                  Graphic? hit;
                                  for (final g in s.scene.graphics.reversed) {
                                    if (g.visible &&
                                        graphicContains(g, point)) {
                                      hit = g;
                                      break;
                                    }
                                  }
                                  _window.selectOnBoard(
                                    hit?.id,
                                    additive:
                                        HardwareKeyboard
                                            .instance
                                            .isShiftPressed ||
                                        HardwareKeyboard
                                            .instance
                                            .isControlPressed ||
                                        HardwareKeyboard.instance.isMetaPressed,
                                  );
                                },
                          onDoubleTap:
                              _window.preview ||
                                  _window.drawingOrder.state.active
                              ? null
                              : () {
                                  final selected = s.scene.graphics
                                      .where((g) => s.selection.contains(g.id))
                                      .firstOrNull;
                                  if (selected?.text != null) {
                                    _window.guarded(
                                      () => _media.textEditor(selected),
                                    );
                                  } else if (selected != null &&
                                      ImageElement.of(selected) != null &&
                                      !selected.locked) {
                                    _window.guarded(
                                      () => _media.imageSettings(selected),
                                    );
                                  }
                                },
                          onPanStart:
                              _window.preview ||
                                  _window.drawingOrder.state.active
                              ? null
                              : (d) => _window.boardGestures.start(
                                  d,
                                  state: s,
                                  viewport: box.biggest,
                                  fit: fit,
                                  moveOnly: _window.drawing.state.moveOnly,
                                ),
                          onPanUpdate:
                              _window.preview ||
                                  _window.drawingOrder.state.active
                              ? null
                              : (d) => _window.boardGestures.update(
                                  d,
                                  viewport: box.biggest,
                                  fit: fit,
                                  snap: _window.snap,
                                ),
                          onPanEnd:
                              _window.preview ||
                                  _window.drawingOrder.state.active
                              ? null
                              : (_) => _window.boardGestures.end(),
                          onPanCancel:
                              _window.preview ||
                                  _window.drawingOrder.state.active
                              ? null
                              : _window.boardGestures.end,
                          onSecondaryTapUp:
                              _window.preview ||
                                  _window.drawingOrder.state.active
                              ? null
                              : (d) => _artwork.showContext(d.globalPosition),
                          child: _order.orderSurface(
                            s,
                            fit,
                            display,
                            RepaintBoundary(
                              child: CustomPaint(
                                size: display,
                                painter: ScenePainter(
                                  renderer: _window.renderer,
                                  plan: plan,
                                  time: _window.time,
                                  clock: _window.preview
                                      ? _window.previewTime
                                      : null,
                                  editorScene: _window.preview
                                      ? null
                                      : s.sceneIndex,
                                  editorSceneId: _window.preview
                                      ? null
                                      : s.scene.id,
                                  selection: s.selection,
                                  guideX: _window.boardGestures.guideX,
                                  guideY: _window.boardGestures.guideY,
                                  handleDistance:
                                      24 /
                                      (fit *
                                          _window.transform.value
                                              .getMaxScaleOnAxis()),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if (!_window.preview && !s.busy && !_window.drawingOrder.state.active)
            _controls.drawingToolbar(s),
          _controls.actions(s, plan),
          if (s.busy)
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: AppLinearProgressIndicator(minHeight: 2),
            ),
        ],
      ),
    );
  }
}
