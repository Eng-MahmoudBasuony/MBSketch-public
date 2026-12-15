import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../camera_workspace/presentation/camera_editor/camera_draft_cubit.dart';
import '../../../../camera_workspace/presentation/camera_editor/camera_effect_dialog.dart';
import '../../../../camera_workspace/presentation/camera_editor/camera_panel.dart';
import '../../../../camera_workspace/presentation/camera_editor/widgets/camera_canvas.dart';
import '../../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../../design_system/presentation/feedback/app_feedback.dart';
import '../../../../focus/domain/focus_effect.dart';
import '../../../../focus/domain/focus_targets.dart';
import '../editor_session.dart';
import 'playback_actions.dart';

final class CameraActions {
  CameraActions(this._window, this._playback);

  final EditorSession _window;
  final PlaybackActions _playback;

  Completer<Scene?>? cameraCompletion;
  bool cameraEditingModal = false;
  BuildContext? _cameraModalContext;
  StateSetter? _refreshCameraModal;

  void finishCameraDraft({bool save = false, bool remove = false}) {
    final draft = _window.cameraDraft;
    if (draft == null) return;
    final result = save || remove ? draft.result(remove: remove) : null;
    if (save && result == null) return;
    _window.cameraPreview.stop();
    final modal = _cameraModalContext;
    _cameraModalContext = null;
    _refreshCameraModal = null;
    if (modal != null && modal.mounted) Navigator.of(modal).pop();
    final completion = cameraCompletion;
    _window.updateView(() {
      _window.cameraDraft = null;
      cameraEditingModal = false;
      cameraCompletion = null;
    });
    draft.close();
    if (completion != null && !completion.isCompleted) {
      completion.complete(result);
    }
  }

  Future<Scene?> openCameraDraft(
    Scene scene, {
    CameraMove? original,
    FocusEffect? focus,
    List<String>? targetIds,
    bool modal = false,
  }) async {
    if (_window.cameraDraft != null) finishCameraDraft();
    _window.scaffoldKey.currentState?.closeDrawer();
    _window.scaffoldKey.currentState?.closeEndDrawer();
    _playback.stop(resetTime: false);
    _window.drawing.cancel();
    _window.drawingOrder.cancel();
    final state = _window.editor.state;
    final segment = state.plan?.segments
        .where((s) => FocusTargets.sharesArtwork(scene, s.plan))
        .firstOrNull;
    if (segment == null || state.busy) {
      throw const FormatException('Wait for the scene to finish loading.');
    }
    final targets =
        targetIds ?? FocusTargets.selection(scene, state.selection).ids;
    final draft = CameraDraftCubit(
      scene: scene,
      settings: state.project.settings,
      sourcePlan: segment.plan,
      original: original,
      focus: focus,
      targets: targets,
      start: (_window.time - segment.contentStart).clamp(
        0,
        segment.plan.duration,
      ),
    );
    final completion = Completer<Scene?>();
    _window.updateView(() {
      _window.cameraDraft = draft;
      cameraEditingModal = modal;
      cameraCompletion = completion;
    });
    if (modal) {
      await showDialog<void>(
        context: _window.context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, refresh) {
            _cameraModalContext = ctx;
            _refreshCameraModal = refresh;
            return AppDialog.surface(
              child: SizedBox(
                width: 960,
                height: MediaQuery.sizeOf(ctx).height * .8,
                child: Row(
                  children: [
                    SizedBox(width: 320, child: cameraInspector()),
                    Expanded(
                      child: CameraCanvas(
                        draft: draft,
                        renderer: _window.renderer,
                        clock: _window.cameraPreview.clock,
                        previewing: _window.cameraPreview.playing,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
      _cameraModalContext = null;
      _refreshCameraModal = null;
      if (identical(_window.cameraDraft, draft)) finishCameraDraft();
    }
    final result = await completion.future;
    if (!_window.mounted ||
        scene.id != _window.editor.state.scene.id ||
        !identical(state.project, _window.editor.state.project)) {
      if (_window.mounted && result != null) {
        _window.message(
          'Camera edit discarded because the project changed.',
          kind: FeedbackKind.warning,
        );
      }
      return null;
    }
    return result;
  }

  void previewCameraDraft() {
    final draft = _window.cameraDraft;
    if (draft == null) return;
    void refresh() {
      if (!_window.mounted) return;
      _window.updateView(() {});
      _refreshCameraModal?.call(() {});
    }

    if (_window.cameraPreview.playing) {
      _window.cameraPreview.stop();
    } else {
      final state = draft.state;
      _window.cameraPreview.start(
        start: state.focus?.start ?? state.move.start,
        end: state.focus?.end ?? state.move.end,
        onFinished: refresh,
      );
    }
    refresh();
  }

  Widget cameraInspector() => CameraPanel(
    draft: _window.cameraDraft!,
    previewing: _window.cameraPreview.playing,
    onCancel: finishCameraDraft,
    onSave: () => finishCameraDraft(save: true),
    onDelete: () => finishCameraDraft(remove: true),
    onPreview: previewCameraDraft,
    onCurrentView: () {
      final scale = _window.transform.value.getMaxScaleOnAxis();
      final center =
          MatrixUtils.transformPoint(
            Matrix4.inverted(_window.transform.value),
            Offset(
              _window.boardDisplay.width / 2,
              _window.boardDisplay.height / 2,
            ),
          ) /
          _window.boardFit;
      _window.cameraDraft!.frame(center, scale.clamp(.01, 100));
    },
  );
  Future<void> addCameraMovement() async {
    final state = _window.editor.state;
    final updated = await openCameraDraft(state.scene);
    if (updated != null &&
        _window.mounted &&
        identical(state.project, _window.editor.state.project)) {
      _window.editor.replaceScene(updated);
    }
  }

  Future<Scene?> editFocus(
    Scene scene,
    List<String> targetIds, {
    FocusEffect? original,
  }) async {
    final state = _window.editor.state;
    final scenePlan = state.plan?.segments
        .where(
          (segment) =>
              identical(segment.plan.scene, scene) ||
              (original != null &&
                  FocusTargets.sharesArtwork(scene, segment.plan)),
        )
        .firstOrNull
        ?.plan;
    if (state.busy ||
        scenePlan == null ||
        !identical(state.plan?.project, state.project)) {
      throw const FormatException('Wait for the scene to finish loading.');
    }
    final defaultStart =
        original?.start ??
        FocusTargets(scene, targetIds).defaultStart(scenePlan);
    final effect =
        original ??
        FocusEffect.selection(
          id: newId(),
          targetIds: targetIds,
          start: defaultStart,
        );
    return openCameraDraft(scene, focus: effect, targetIds: targetIds);
  }

  Future<void> focusSelectedElement() async {
    final state = _window.editor.state;
    final targets = FocusTargets.selection(state.scene, state.selection);
    if (!targets.canRefresh) {
      throw const FormatException('Select at least one visible element.');
    }
    final existing = state.scene.cameras
        .where(FocusEffect.isFirst)
        .map(FocusEffect.of)
        .whereType<FocusEffect>()
        .where(
          (f) =>
              f.targetIds.length == targets.ids.length &&
              f.targetIds.every(targets.ids.contains),
        )
        .firstOrNull;
    final updated = await editFocus(
      state.scene,
      targets.ids,
      original: existing,
    );
    if (updated != null &&
        _window.mounted &&
        identical(state.project, _window.editor.state.project)) {
      _window.editor.replaceScene(updated);
    }
  }

  Future<Scene?> editCameraEffect(Scene scene, CameraMove camera) async {
    final focus = FocusEffect.of(camera);
    if (focus != null) {
      return editFocus(scene, focus.targetIds, original: focus);
    }
    return openCameraDraft(scene, original: camera);
  }

  Future<CameraMove?> cameraDialog([
    CameraMove? original,
    Scene? sceneOverride,
  ]) => showCameraEffectDialog(
    _window.context,
    editor: _window.editor,
    renderer: _window.renderer,
    original: original,
    sceneOverride: sceneOverride,
  );
}
