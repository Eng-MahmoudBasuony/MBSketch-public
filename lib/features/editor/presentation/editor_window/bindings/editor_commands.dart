import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart' hide Transition;

import '../../../../app_info/presentation/app_info/app_info_route.dart';
import '../../../../appearance/presentation/language/language_cubit.dart';
import '../../../../audio_leveling/presentation/audio_leveling/audio_leveling_route.dart';
import '../../../../video_annotation/presentation/workspace/native_video_workspace.dart';
import '../../../domain/document/editor_cubit.dart';
import '../editor_session.dart';
import 'camera_actions.dart';
import 'drawing_order_actions.dart';
import 'playback_actions.dart';
import 'project_actions.dart';
import 'scene_actions.dart';
import 'selection_actions.dart';

final class EditorCommands {
  EditorCommands({
    required this._window,
    required this._camera,
    required this._order,
    required this._playback,
    required this._projects,
    required this._scenes,
    required this._selection,
  });

  final EditorSession _window;
  final CameraActions _camera;
  final DrawingOrderActions _order;
  final PlaybackActions _playback;
  final ProjectActions _projects;
  final SceneActions _scenes;
  final SelectionActions _selection;

  Map<String, VoidCallback?> nativeCommands(EditorState s) {
    final available = _window.ready && !_window.exporting && !s.busy;
    final editing =
        available &&
        _window.launched &&
        !_window.preview &&
        !_window.drawingOrder.state.active;
    final selected = s.scene.graphics
        .where((g) => s.selection.contains(g.id))
        .toList();
    final mutable = selected.any((g) => !g.locked);
    VoidCallback run(Future<void> Function() action) =>
        () => _window.guarded(action);
    return {
      'About MBSketch': available
          ? run(() => AppInfoRoute.open(_window.context))
          : null,
      'What’s New': available
          ? run(
              () => AppInfoRoute.open(
                _window.context,
                destination: AppInfoDestination.history,
              ),
            )
          : null,
      'New Project': available ? run(_projects.newProject) : null,
      'Open Project': available ? run(_projects.openProject) : null,
      if (nativeVideoWorkspaceSupported)
        'Video annotation': available && !_window.videoWorkspaceOpen
            ? run(_projects.openVideoWorkspace)
            : null,
      'Save Project': editing && !_window.projectSave.state.saving
          ? run(() async {
              await _projects.save();
            })
          : null,
      'Save a New Copy': editing && !_window.projectSave.state.saving
          ? run(() async {
              await _projects.save(asCopy: true);
            })
          : null,
      'Close Project': available && _window.launched
          ? run(() async {
              if (await _projects.mayClose() && _window.mounted) {
                _playback.stop();
                unawaited(_window.connection?.stop());
                _window.updateView(() => _window.launched = false);
              }
            })
          : null,
      'Project Settings': editing ? run(_scenes.projectSettings) : null,
      'Scene Settings': editing ? run(_scenes.sceneSettings) : null,
      'Synchronize scene with narration': editing && !kIsWeb
          ? run(_scenes.synchronizeScene)
          : null,
      'Unify narration loudness': editing && supportsLoudnessLeveling
          ? run(_scenes.levelNarration)
          : null,
      'Export': editing ? run(_window.export) : null,
      'Undo': available && _window.launched && _window.drawingOrder.state.active
          ? _window.drawingOrder.state.canUndo
                ? () => _order.editDrawingOrder(_window.drawingOrder.undoChoice)
                : null
          : editing && _window.editor.canUndo
          ? _window.editor.undo
          : null,
      'Redo': editing && _window.editor.canRedo ? _window.editor.redo : null,
      'Copy': editing && selected.isNotEmpty
          ? () {
              _window.editor.copy();
              _window.updateView(() {});
            }
          : null,
      'Cut': editing && mutable ? _window.editor.cut : null,
      'Paste': editing && _window.editor.canPaste ? _window.editor.paste : null,
      'Select All': editing && s.scene.graphics.isNotEmpty
          ? _selection.selectAllWithoutReveal
          : null,
      'Duplicate': editing && selected.isNotEmpty
          ? _window.editor.duplicate
          : null,
      'Delete': _window.cameraDraft != null
          ? _window.cameraDraft!.originalId != null ||
                    _window.cameraDraft!.originalFocusId != null
                ? () => _camera.finishCameraDraft(remove: true)
                : null
          : editing && mutable
          ? _window.editor.deleteSelection
          : null,
      'Group':
          editing && selected.length > 1 && selected.every((g) => !g.locked)
          ? _window.editor.group
          : null,
      'Ungroup': editing && selected.any((g) => g.groupId != null && !g.locked)
          ? _window.editor.ungroup
          : null,
      'Zoom In': editing ? () => _selection.zoom(1.25) : null,
      'Zoom Out': editing ? () => _selection.zoom(.8) : null,
      'Zoom to Fit': editing
          ? () => _window.transform.value = Matrix4.identity()
          : null,
      'Zoom to Selection': editing && selected.isNotEmpty
          ? () => _selection.zoomToSelection(s)
          : null,
      'Preview': editing ? run(() => _playback.startPreview()) : null,
      'Stop Preview': _window.preview && !_window.exporting
          ? _playback.stop
          : null,
      for (final mode in ThemeMode.values)
        mode.name: available ? () => _window.widget.onTheme(mode) : null,
      'English': available
          ? run(() => _window.context.read<LanguageCubit>().setLanguage('en'))
          : null,
      'العربية': available
          ? run(() => _window.context.read<LanguageCubit>().setLanguage('ar'))
          : null,
    };
  }
}
