import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/scene_sync/domain/contracts/speech_engine.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_document.dart';

class SpeechFixture implements SpeechTimingEngine {
  bool closed = false;
  @override
  String get identity => 'test';
  @override
  Future<bool> ready() async => true;
  @override
  Future<void> close() async {
    closed = true;
  }

  @override
  Future<void> cancel() async {}
  @override
  Future<void> prepare(void Function(double) progress) async {}
  @override
  Future<SpeechTranscript> analyze(
    SceneAudioClip clip, {
    required String language,
    String vocabulary = '',
  }) async {
    expect(clip.start, .5);
    return SpeechTranscript(
      engine: identity,
      fingerprint: 'local',
      words: const [
        SpeechWord('إف', .6, .7, 1),
        SpeechWord('تي', .7, .8, 1),
        SpeechWord('بي،', .8, .9, 1),
        SpeechWord('للخادِم', 1.2, 1.5, 1),
        SpeechWord('والخادم', 1.9, 2.1, 1),
      ],
    );
  }
}
