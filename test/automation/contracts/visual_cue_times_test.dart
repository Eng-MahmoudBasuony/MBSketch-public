import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/automation/domain/narration/visual_cue_times.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_document.dart';

void main() {
  const a = (id: 'shape', stroke: 1), b = (id: 'caption', stroke: 1);
  const word = SpeechWord('data', 1, 2, 1);
  test('one mention can time two elements across a pause', () {
    final times = visualCueTimes(['shape', 'caption'], {a: word, b: word}, [
      (start: 1.25, end: 1.375),
      (start: 1.625, end: 2.5),
    ], 24);
    expect(times[a], 1.25);
    expect(times[b], 1.75);
  });
  test('do not shift a second element beyond a short mention', () {
    final times = visualCueTimes(['shape', 'caption'], {a: word, b: word}, [
      (start: 1.9, end: 3.0),
    ], 24);
    expect(times, {a: 1.9});
  });
}
