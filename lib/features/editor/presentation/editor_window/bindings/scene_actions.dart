import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../audio_leveling/presentation/audio_leveling/audio_leveling_route.dart';
import '../../../../camera_workspace/presentation/camera_editor/camera_actions.dart';
import '../../../../design_profiles/domain/project_design_profiles.dart';
import '../../../../design_system/presentation/context_menu_position.dart';
import '../../../../design_system/presentation/menus/app_menu.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../../project_settings/presentation/project_settings/project_settings_route.dart';
import '../../../../scene_audio/presentation/audio_editor/background_music_dialog.dart';
import '../../../../scene_audio/presentation/audio_editor/scene_audio_dialog.dart';
import '../../../../scene_settings/presentation/scene_settings/scene_settings_dialog.dart';
import '../../../../scene_sync/presentation/scene_sync/scene_sync_route.dart';
import '../../../../timeline_view/domain/sessions/playback_scope_cubit.dart';
import '../editor_session.dart';
import 'camera_actions.dart';
import 'playback_actions.dart';

final class SceneActions {
  SceneActions({
    required this._window,
    required this._camera,
    required this._playback,
  });

  final EditorSession _window;
  final CameraActions _camera;
  final PlaybackActions _playback;

  Future<void> cameraContext(int index, CameraMove camera, Offset point) async {
    final source = _window.editor.state.project;
    final scene = source.scenes[index];
    final value = await showMenu<String>(
      context: _window.context,
      position: contextMenuPosition(_window.context, point),
      shape: menuShape(_window.context),
      items: [
        AppMenuItem(
          value: 'edit',
          child: AppText(_window.localize(AppString.edit)),
        ),
        AppMenuItem(
          value: 'duplicate',
          child: AppText(_window.localize(AppString.duplicate)),
        ),
        AppMenuItem(
          value: 'toggle',
          child: AppText(
            (camera.enabled
                ? _window.localize(AppString.disableWithoutRemovingSettings)
                : _window.localize(AppString.enableCameraMovement)),
          ),
        ),
        AppMenuItem(
          value: 'delete',
          child: AppText(_window.localize(AppString.deleteMovement)),
        ),
      ],
    );
    if (!_window.mounted ||
        !identical(source, _window.editor.state.project) ||
        value == null) {
      return;
    }
    await _window.guarded(() async {
      _playback.stop(resetTime: false);
      _window.editor.selectScene(index);
      if (value == 'edit') {
        final result = await _camera.editCameraEffect(scene, camera);
        if (result != null && identical(source, _window.editor.state.project)) {
          _window.editor.replaceScene(result);
        }
        return;
      }
      final result = switch (value) {
        'delete' => removeCamera(scene, camera),
        'duplicate' => duplicateCamera(scene, source.settings, camera),
        _ => toggleCamera(scene, camera),
      };
      _window.editor.replaceScene(result);
    });
  }

  Future<void> sceneContext(int index, Offset point) async {
    _window.editor.selectScene(index);
    final value = await showMenu<String>(
      context: _window.context,
      position: contextMenuPosition(_window.context, point),
      shape: menuShape(_window.context),
      constraints: const BoxConstraints(minWidth: 224, maxWidth: 320),
      items: [
        for (final (v, l) in [
          ('preview', 'Preview Scene'),
          ('settings', 'Scene Settings'),
          ('duplicate', 'Duplicate Scene'),
          ('template', 'Save as Template'),
          ('delete', 'Delete Scene'),
        ])
          AppMenuItem(value: v, child: AppText(_window.localizeMessage(l))),
      ],
    );
    await _window.guarded(() async {
      switch (value) {
        case 'preview':
          await _playback.startPreview(sceneOnly: true);
        case 'settings':
          await sceneSettings();
        case 'duplicate':
          _window.editor.duplicateScene();
        case 'template':
          await _window.libraryCubit.addTemplate(
            portableDesignProfileScene(
              _window.editor.state.project,
              _window.editor.state.scene,
            ),
          );
        case 'delete':
          _window.editor.deleteScene();
      }
    });
  }

  Future<void> projectSettings() => showProjectSettingsDialog(
    _window.context,
    editor: _window.editor,
    picker: _window.pickerMemory,
  );

  Future<void> sceneSettings() => showSceneSettingsDialog(
    _window.context,
    editor: _window.editor,
    openCamera: (scene, {original}) =>
        _camera.openCameraDraft(scene, original: original, modal: true),
    openVoiceover: () => _window.guarded(() => audioSettings(true)),
  );

  Future<void> editSceneNarration(int index, {String? clipId}) async {
    _playback.stop(resetTime: false);
    _window.editor.selectScene(index);
    _window.playbackScope.chooseClip(
      PlaybackTarget.voiceover,
      _window.editor.state.scene.id,
      audioClipId: clipId,
    );
    await manageSceneAudio(initialClipId: clipId);
  }

  Future<void> manageSceneAudio({String? initialClipId}) async {
    if (_window.editor.state.plan == null || _window.editor.state.busy) {
      await _window.editor.rebuild();
    }
    if (!_window.mounted || _window.editor.state.plan == null) return;
    await showSceneAudioDialog(
      _window.context,
      editor: _window.editor,
      waveforms: _window.waveforms,
      picker: _window.pickerMemory,
      initialClipId: initialClipId,
      pickWhenEmpty: true,
      sceneDuration: _window
          .editor
          .state
          .plan!
          .segments[_window.editor.state.sceneIndex]
          .plan
          .duration,
    );
  }

  Future<void> levelNarration() async {
    _playback.stop(resetTime: false);
    await showAudioLeveling(
      _window.context,
      editor: _window.editor,
      waveforms: _window.waveforms,
    );
  }

  Future<void> synchronizeScene() async {
    _playback.stop(resetTime: false);
    await showSceneSynchronization(
      _window.context,
      editor: _window.editor,
      waveforms: _window.waveforms,
      picker: _window.pickerMemory,
    );
  }

  Future<void> audioSettings(bool voice) async {
    if (voice) {
      await manageSceneAudio();
      return;
    }
    await showBackgroundMusicDialog(
      _window.context,
      editor: _window.editor,
      pickerMemory: _window.pickerMemory,
    );
  }
}
