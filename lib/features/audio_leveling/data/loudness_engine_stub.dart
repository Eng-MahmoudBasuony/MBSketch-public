import '../../../core/document/domain/project.dart';
import '../domain/audio_leveling.dart';
import 'loudness_engine.dart';

bool get supportsLoudnessLeveling => false;

class LocalLoudnessEngine implements LoudnessEngine {
  @override
  Future<LoudnessMeasurement> measure(SceneAudioClip audio) async =>
      throw UnsupportedError(
        'Loudness processing is unavailable on this platform.',
      );
  @override
  Future<AudioClip> render(
    SceneAudioClip audio,
    double target,
    LoudnessMeasurement measured,
  ) async => throw UnsupportedError(
    'Loudness processing is unavailable on this platform.',
  );
  @override
  Future<void> cancel() async {}
  @override
  Future<void> close() async {}
}
