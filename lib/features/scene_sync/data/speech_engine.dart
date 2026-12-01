import '../../../core/document/domain/project.dart';
import '../domain/sync_document.dart';

export 'speech_engine_stub.dart' if (dart.library.io) 'speech_engine_io.dart';

abstract interface class SpeechTimingEngine {
  String get identity;
  Future<bool> ready();
  Future<void> prepare(void Function(double) progress);
  Future<SpeechTranscript> analyze(
    SceneAudioClip clip, {
    required String language,
    String vocabulary = '',
  });
  Future<void> cancel();
  Future<void> close();
}
