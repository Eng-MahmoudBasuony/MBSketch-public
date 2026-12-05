import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/media/application/waveform_cubit.dart';
import 'package:mbsketch/features/audio_leveling/application/audio_leveling_draft_cubit.dart';
import 'package:mbsketch/features/audio_leveling/application/narration_leveling_document.dart';
import 'package:mbsketch/features/audio_leveling/data/loudness_engine.dart';
import 'package:mbsketch/features/audio_leveling/domain/audio_leveling.dart';

NarrationEntry entry(String scene, String clip) => NarrationEntry(
  scene,
  'Scene $scene',
  SceneAudioClip(
    id: clip,
    start: 0,
    sourceDuration: 2,
    clip: const AudioClip(name: 'matched', data: 'bytes'),
  ),
);

class _Document implements NarrationLevelingDocument {
  @override
  final entries = [entry('b', '1'), entry('a', '2'), entry('b', '3')];
  int applied = 0;
  @override
  bool get isCurrent => true;
  @override
  Stream<void> get changes => const Stream.empty();
  @override
  bool apply(List<PreparedAudioLevel> results) {
    applied++;
    return true;
  }
}

class _Engine implements LoudnessEngine {
  @override
  Future<LoudnessMeasurement> measure(SceneAudioClip audio) async =>
      const LoudnessMeasurement(integrated: -16, truePeak: -2);
  @override
  Future<AudioClip> render(
    SceneAudioClip audio,
    double target,
    LoudnessMeasurement measured,
  ) async => throw StateError('Already matched clips must not render');
  @override
  Future<void> cancel() async {}
  @override
  Future<void> close() async {}
}

void main() {
  test(
    'groups retain first scene order and immutable per-scene clip order',
    () {
      final document = _Document();
      final groups = groupNarrationEntries(document.entries);
      expect(groups.map((g) => g.sceneId), ['b', 'a']);
      expect(groups.first.entries.map((e) => e.audio.id), ['1', '3']);
      expect(() => groups.clear(), throwsUnsupportedError);
      expect(() => groups.first.entries.clear(), throwsUnsupportedError);
    },
  );
  test('review belongs to measured generation; duplicate no-op and closed callbacks cannot apply', () async {
    final document = _Document();
    final cubit = AudioLevelingDraftCubit(
      document,
      WaveformRepository(),
      _Engine(),
    );
    addTearDown(() async {
      if (!cubit.isClosed) await cubit.close();
    });
    expect(cubit.state.step, AudioLevelingStep.measure);
    await cubit.analyze();
    expect(cubit.state.resultsByKey.keys, document.entries.map((e) => e.key));
    expect(cubit.state.changedCount, 0);
    expect(cubit.state.unchangedCount, 3);
    expect(cubit.applyReviewed(), isFalse);
    cubit.review(true);
    expect(cubit.state.step, AudioLevelingStep.ready);
    expect(cubit.applyReviewed(), isTrue);
    cubit.review(false);
    cubit.review(true);
    expect(cubit.applyReviewed(), isFalse);
    expect(document.applied, 1);
    await cubit.analyze();
    expect(cubit.state.reviewed, isFalse);
    cubit.review(true);
    expect(cubit.state.readyToApply, isTrue);
    await cubit.close();
    expect(cubit.apply(), isFalse);
    expect(cubit.applyReviewed(), isFalse);
    expect(document.applied, 1);
  });
}
