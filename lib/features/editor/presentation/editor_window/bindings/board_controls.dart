import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart' hide Transition;

import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/layout/touch_target_scope.dart';
import '../../../../design_system/presentation/feedback/app_feedback.dart';
import '../../../../design_system/presentation/menus/app_menu.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../../drawing/domain/drawing_geometry.dart';
import '../../../../drawing/presentation/drawing_canvas/widgets/drawing_toolbar.dart';
import '../../../../drawing_order/presentation/order_editor/drawing_order_cubit.dart';
import '../../../../snapshot/domain/scene_snapshot.dart';
import '../../../../snapshot/presentation/snapshot/snapshot_cubit.dart';
import '../../../domain/document/editor_cubit.dart';
import '../editor_session.dart';
import 'artwork_actions.dart';
import 'camera_actions.dart';
import 'drawing_order_actions.dart';
import 'playback_actions.dart';
import 'selection_actions.dart';
import '../../../../../core/rendering/timeline.dart';

/// Binds board overlays to the editor's existing commands and captured plan.
final class BoardControls {
  BoardControls({
    required this._window,
    required this._artwork,
    required this._camera,
    required this._order,
    required this._playback,
    required this._selection,
  });

  final EditorSession _window;
  final ArtworkActions _artwork;
  final CameraActions _camera;
  final DrawingOrderActions _order;
  final PlaybackActions _playback;
  final SelectionActions _selection;

  Widget drawingToolbar(EditorState s) => Positioned(
    bottom: 8,
    left: 8,
    right: 8,
    child: Align(
      alignment: Alignment.topCenter,
      child: DrawingToolbar(
        cubit: _window.drawing,
        onColorChanged: _window.editor.recolorDrawingSelection,
        onFocusElement:
            s.scene.graphics.any((g) => s.selection.contains(g.id) && g.visible)
            ? () => _window.guarded(_camera.focusSelectedElement)
            : null,
        onPreviewSelection: s.selection.isNotEmpty && s.plan != null
            ? () => _window.guarded(_playback.previewSelectedSegment)
            : null,
        onDeleteSelection:
            s.scene.graphics.any(
              (g) => s.selection.contains(g.id) && g.visible && !g.locked,
            )
            ? _window.editor.deleteSelection
            : null,
        onEditShape:
            s.selection.length == 1 &&
                s.scene.graphics.any(
                  (g) =>
                      s.selection.contains(g.id) &&
                      !g.locked &&
                      g.visible &&
                      DrawingGeometry.canEditStyle(g),
                )
            ? () => _window.guarded(_selection.editSelectedShape)
            : null,
      ),
    ),
  );

  Widget actions(EditorState s, ProjectPlan? plan) => Align(
    alignment: Alignment.topCenter,
    child: Material(
      elevation: 2,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!_window.preview && !_window.drawingOrder.state.active)
              TouchTargetScope(
                child: AppMenuButton<DrawingOrderScope>(
                  tooltip: _window.localize(AppString.drawingOrder),
                  icon: const Icon(Icons.format_list_numbered),
                  onSelected: _order.beginDrawingOrder,
                  itemBuilder: (_) => [
                    AppMenuItem(
                      value: DrawingOrderScope.scene,
                      enabled:
                          !s.busy &&
                          !_window.exporting &&
                          s.scene.graphics.any((g) => g.visible),
                      child: AppText(_window.context.l10n.orderWholeScene),
                    ),
                    AppMenuItem(
                      value: DrawingOrderScope.selection,
                      enabled:
                          !s.busy &&
                          !_window.exporting &&
                          s.scene.graphics.any(
                            (g) => g.visible && s.selection.contains(g.id),
                          ),
                      child: AppText(_window.context.l10n.orderSelection),
                    ),
                  ],
                ),
              ),
            if (!_window.preview && !_window.drawingOrder.state.active)
              _window.icon(
                _artwork.completingArtwork
                    ? Icons.hourglass_top
                    : Icons.auto_fix_high,
                'Complete selected artwork with AI',
                s.busy ||
                        _window.exporting ||
                        _artwork.completingArtwork ||
                        s.selection.isEmpty
                    ? null
                    : () => _artwork.editAction('completeArtwork'),
              ),
            _window.icon(Icons.zoom_out, 'Zoom Out', () => _selection.zoom(.8)),
            _window.icon(Icons.zoom_in, 'Zoom In', () => _selection.zoom(1.25)),
            _window.icon(
              Icons.fit_screen,
              'Zoom to Fit',
              () => _window.transform.value = Matrix4.identity(),
            ),
            _window.icon(
              Icons.center_focus_strong,
              'Zoom to Selection',
              () => _selection.zoomToSelection(s),
            ),
            BlocBuilder<SnapshotCubit, bool>(
              bloc: _window.snapshots,
              builder: (context, saving) => _window.icon(
                saving ? Icons.hourglass_top : Icons.photo_camera_outlined,
                saving
                    ? 'Saving snapshot...'
                    : 'Save board snapshot (PNG, 4K+)',
                saving || s.busy || _window.exporting || plan == null
                    ? null
                    : () => _window.guarded(() async {
                        final request = SceneSnapshot(
                          plan: plan,
                          time: _window.time,
                          sceneId: _window.preview ? null : s.scene.id,
                        );
                        final result = await _window.snapshots.capture(request);
                        if (_window.mounted && result == SnapshotResult.saved) {
                          _window.message(
                            _window.localize(AppString.snapshotSaved),
                            kind: FeedbackKind.success,
                          );
                        }
                      }),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
