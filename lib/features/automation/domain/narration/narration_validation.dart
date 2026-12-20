import '../../../../core/document/domain/project.dart';
import '../../../../core/document/domain/scene_audio_rules.dart';
import '../../../../core/rendering/timeline.dart';
import '../drawing_style.dart';

void validateNarration(
  ScenePlan plan,
  ProjectSettings settings,
  Object? groups,
) {
  final scene = plan.scene;
  final layers = plan.graphics;
  final audio = scene.audioClips;
  if (audio.isEmpty) throw const EditFailure('NO_NARRATION');
  if (layers.isEmpty ||
      layers.length > 256 ||
      settings.entrance != Entrance.handDrawn ||
      scene.graphics.map((g) => g.id).toSet().length != scene.graphics.length ||
      layers.any(
        (l) =>
            l.graphic.locked ||
            l.graphic.groupId != null ||
            l.graphic.isGeneratedSpeechEmphasis ||
            l.exit != null ||
            l.graphic.sourceJson.containsKey(graphicSynchronizationKey),
      )) {
    throw const EditFailure('UNSUPPORTED_SYNC_SCENE');
  }
  if (audio.length > maxSceneAudioClips ||
      audio.fold<int>(0, (n, c) => n + c.clip.data.length) >
          maxSceneAudioBytes * 4 ~/ 3 + 128) {
    throw const EditFailure('NARRATION_TOO_LARGE');
  }
  if (groups != null &&
      (groups is! List ||
          groups.length != audio.length ||
          groups.any((n) => n is! int || n < 1) ||
          groups.cast<int>().reduce((a, b) => a + b) != layers.length)) {
    throw const EditFailure('INVALID_LAYER_COUNTS');
  }
}
