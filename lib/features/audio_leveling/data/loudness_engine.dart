import '../../../core/document/domain/project.dart';
import '../domain/audio_leveling.dart';
export 'loudness_engine_stub.dart'
    if (dart.library.io) 'loudness_engine_io.dart';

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
