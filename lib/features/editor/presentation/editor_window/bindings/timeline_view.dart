import 'package:flutter/material.dart';

import '../../../../timeline_view/domain/sessions/playback_scope_cubit.dart';
import '../../../../timeline_view/presentation/timeline/timeline_panel.dart';
import '../../../../timeline_view/presentation/timeline/timeline_view_cubit.dart';
import '../../../../timeline_view/presentation/timeline/widgets/timeline_range_controls.dart';
import '../../../../timeline_view/presentation/timeline/widgets/timeline_strip.dart';
import '../../../domain/document/editor_cubit.dart';
import '../editor_session.dart';
import '../widgets/editor_playback_controls.dart';
import 'camera_actions.dart';
import 'playback_actions.dart';
import 'scene_actions.dart';

final class EditorTimelineView {
  const EditorTimelineView({
    required this.window,
    required this.camera,
    required this.playback,
    required this.scenes,
  });
  final EditorSession window;
  final CameraActions camera;
  final PlaybackActions playback;
  final SceneActions scenes;

  Widget build(EditorState s) {
    final scope = window.playbackScope.state;
    final range = scope.range;
    final plan = s.plan;
    final duration = plan?.duration ?? 0;
    final fit = switch (scope.mode) {
      PlaybackScope.project => TimelineFit.project,
      PlaybackScope.scene => TimelineFit.scene,
      PlaybackScope.selection => TimelineFit.selection,
    };
    return TimelinePanel(
      onAdd: window.editor.addScene,
      projectId: s.project.id,
      plan: plan,
      sceneId: scope.sceneId ?? s.scene.id,
      playbackFit: fit,
      fitRequest: scope.fitRequest,
      scopeRange: range == null ? null : (range.start, range.end),
      selectionRange: scope.mode == PlaybackScope.selection && range != null
          ? (range.start, range.end)
          : null,
      onScopeChanged: (mode) => playback.choosePlaybackScope(switch (mode) {
        TimelineFit.scene => PlaybackScope.scene,
        TimelineFit.selection => PlaybackScope.selection,
        _ => PlaybackScope.project,
      }),
      currentTime: () => window.time,
      playbackControls: EditorPlaybackControls(
        clock: window.previewTime,
        duration: duration,
        mode: scope.mode,
        playing: window.playing,
        onToggle:
            s.busy ||
                window.exporting ||
                window.cameraDraft != null ||
                !scope.playable
            ? null
            : playback.togglePlay,
        onStop: window.preview ? playback.stop : null,
      ),
      rangeControls: TimelineRangeControls(
        scope: scope,
        onLoopChanged: window.playbackScope.setLoop,
        onAdjustRange: () => window.guarded(playback.adjustPreviewRange),
      ),
      tracks: (view) => TimelineStrip(
        waveforms: window.waveforms,
        project: s.project,
        plan: plan,
        renderer: window.renderer,
        zoom: 1,
        view: view,
        clock: window.previewTime,
        previewRange: range,
        selectedVoiceoverClipId: scope.audioClipId,
        selectedVoiceoverSceneId:
            scope.mode == PlaybackScope.selection &&
                scope.target == PlaybackTarget.voiceover
            ? scope.sceneId
            : null,
        selectedCameraId:
            window.cameraDraft?.originalId ??
            (scope.mode == PlaybackScope.selection &&
                    scope.target == PlaybackTarget.camera
                ? scope.cameraId
                : null),
        selectedMusic:
            scope.mode == PlaybackScope.selection &&
            scope.target == PlaybackTarget.music,
        onSeek: playback.seek,
        selected: s.sceneIndex,
        onSelect: (i) {
          playback.stop(resetTime: false);
          window.editor.selectScene(i);
        },
        onMenu: scenes.sceneContext,
        onPreview: s.busy || window.exporting
            ? null
            : (i) => window.guarded(() async {
                playback.stop(resetTime: false);
                window.editor.selectScene(i);
                await playback.startPreview(sceneOnly: true);
              }),
        onReorder: (from, to) {
          playback.stop(resetTime: false);
          window.editor.reorderScene(from, to);
        },
        onAdd: window.editor.addScene,
        onMusic: () => window.guarded(() async {
          playback.stop(resetTime: false);
          window.playbackScope.chooseClip(PlaybackTarget.music, s.scene.id);
          await scenes.audioSettings(false);
        }),
        onAudio: (i) => window.guarded(() => scenes.editSceneNarration(i)),
        onAudioClip: (i, clipId) =>
            window.guarded(() => scenes.editSceneNarration(i, clipId: clipId)),
        onAddCamera: () => window.guarded(camera.addCameraMovement),
        onCameraMenu: scenes.cameraContext,
        onCamera: (i, c) => window.guarded(() async {
          playback.stop(resetTime: false);
          window.editor.selectScene(i);

          final original = window.editor.state.scene;
          final updated = await camera.editCameraEffect(original, c);
          if (updated != null &&
              identical(original, window.editor.state.scene)) {
            window.editor.replaceScene(updated);
          }
        }),
      ),
    );
  }
}
