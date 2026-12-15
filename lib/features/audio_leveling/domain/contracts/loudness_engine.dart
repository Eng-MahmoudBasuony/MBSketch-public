import '../../../../core/document/domain/project.dart';
import '../audio_leveling.dart';

abstract interface class LoudnessEngine {
  Future<LoudnessMeasurement> measure(SceneAudioClip audio);
  Future<AudioClip> render(
    SceneAudioClip audio,
    double target,
    LoudnessMeasurement measured,
  );
  Future<void> cancel();
  Future<void> close();
}
