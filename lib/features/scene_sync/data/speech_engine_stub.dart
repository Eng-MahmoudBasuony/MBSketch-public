import '../../../core/document/domain/project.dart';
import '../domain/sync_document.dart';
import 'speech_engine.dart';

SpeechTimingEngine createSpeechTimingEngine() => _UnsupportedSpeech();

class _UnsupportedSpeech implements SpeechTimingEngine {
  @override
  String get identity => 'unavailable';
  @override
  Future<bool> ready() async => false;
  @override
  Future<void> prepare(void Function(double) progress) async =>
      throw UnsupportedError('Local speech analysis requires macOS.');
  @override
  Future<SpeechTranscript> analyze(
    SceneAudioClip clip, {
    required String language,
    String vocabulary = '',
  }) async => throw UnsupportedError('Local speech analysis requires macOS.');
  @override
  Future<void> cancel() async {}
  @override
  Future<void> close() async {}
}
