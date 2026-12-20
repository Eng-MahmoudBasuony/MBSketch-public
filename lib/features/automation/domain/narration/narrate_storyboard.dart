import 'dart:convert';
import 'dart:typed_data';

import '../../../../core/document/domain/project.dart';
import '../../../../core/document/domain/scene_audio_rules.dart';
import '../../../../core/media/waveform_cubit.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../../core/rendering/timeline.dart';
import '../drawing_style.dart';
import 'sync_narration.dart';
import 'video_script.dart';

typedef SpeechRenderer = Future<Uint8List> Function(String voice, String text);

/// Prepare the whole production before committing any editor change.
final class NarrateStoryboard {
  NarrateStoryboard(this.script, this.speak);
  final VideoScript script;
  final SpeechRenderer speak;

  Future<DoodleProject> build(
    DoodleProject video,
    ArtworkStore store,
    bool Function() current,
  ) async {
    final waves = WaveformRepository();
    final scenes = <Scene>[];
    var total = 0.0;
    void check() {
      if (!current()) throw const EditFailure('STALE_CONTEXT');
    }

    for (final (i, scene) in video.scenes.indexed) {
      final lines = script.scenes[i];
      final clips = <SceneAudioClip>[];
      var start = .15;
      for (final line in lines) {
        check();
        final data = base64Encode(await speak(script.voice, line.text));
        check();
        final duration = (await waves.load(data)).duration;
        if (!duration.isFinite || duration <= 0 || (total += duration) > 240) {
          throw const EditFailure('INVALID_SPEECH_DURATION');
        }
        clips.add(
          SceneAudioClip(
            id: newId(),
            start: start,
            sourceDuration: duration,
            clip: AudioClip(
              name: '${script.voice}-${i + 1}-${clips.length + 1}.wav',
              data: data,
            ),
          ),
        );
        start += duration + .18;
      }
      check();
      final voiced = scene.copyWith(
        sourceJson: {
          ...scene.sourceJson,
          sceneNarrationGroupKey: video.id,
          'MBSketchScriptV1': [for (final line in lines) line.text],
        },
        audioClips: clips,
        audioSequential: false,
      );
      final plan = await ScenePlan.build(voiced, video.settings, store);
      check();
      final synced = await syncNarration(
        plan,
        video.settings,
        [for (final line in lines) line.layers],
        current,
        store: store,
        repository: waves,
      );
      check();
      scenes.add(synced.scene);
    }
    return video.copyWith(title: script.title, scenes: scenes);
  }
}
