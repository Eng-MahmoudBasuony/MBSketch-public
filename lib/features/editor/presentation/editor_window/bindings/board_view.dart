import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart' hide Transition;

import '../../../../../core/document/domain/image_element.dart';
import '../../../../../core/rendering/timeline.dart';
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

part '../widgets/board_input.dart';
part '../widgets/board_viewport.dart';
part '../widgets/board_scene.dart';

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
            child: _BoardViewport(
              window: _window,
              media: _media,
              artwork: _artwork,
              order: _order,
              state: s,
              plan: plan,
              drawingEnabled: drawingEnabled,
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
