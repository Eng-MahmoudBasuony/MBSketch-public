import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/controllers/camera_preview_clock.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/controllers/preview_playback_clock.dart';
import 'package:mbsketch/features/segment_preview/domain/preview_range.dart';

void main() {
  test('range end loops exactly or finishes without overshooting', () {
    final clock = PreviewPlaybackClock()..reanchor(2);
    const loop = PreviewRange(2, 3, loop: true);
    expect(clock.advance(const Duration(milliseconds: 250), 10, loop), (
      position: 2.25,
      restart: false,
      finished: false,
    ));
    expect(clock.advance(const Duration(seconds: 1), 10, loop), (
      position: 2.0,
      restart: true,
      finished: false,
    ));
    expect(
      clock.advance(const Duration(seconds: 2), 10, loop.copyWith(loop: false)),
      (position: 3.0, restart: false, finished: true),
    );
    expect(clock.advance(const Duration(seconds: 10), 10, null), (
      position: 10.0,
      restart: false,
      finished: true,
    ));
  });

  test('a scene transition and content each trigger one audio sync', () {
    final scenes = [Scene(id: 'a'), Scene(id: 'b')];
    final plan = ProjectPlan(DoodleProject(scenes: scenes), [
      SceneSegment(ScenePlan(scenes.first, [], 2), 0, 0, Transition.none),
      SceneSegment(ScenePlan(scenes.last, [], 2), 2, .5, Transition.crossfade),
    ], 4.5);
    final clock = PreviewPlaybackClock()..begin(plan, 0);
    expect(clock.enteredAudioPhase(plan, 1.99), isFalse);
    expect(clock.enteredAudioPhase(plan, 2), isTrue);
    expect(clock.enteredAudioPhase(plan, 2.49), isFalse);
    expect(clock.enteredAudioPhase(plan, 2.5), isTrue);
    expect(clock.enteredAudioPhase(plan, 3), isFalse);
    clock.begin(plan, 0);
    expect(clock.enteredAudioPhase(plan, 0), isFalse);
  });

  testWidgets(
    'camera restart cancels the old timer and dispose cancels pending work',
    (tester) async {
      final camera = CameraPreviewClock();
      var completions = 0;
      void run(double start) => camera.start(
        start: start,
        end: start,
        onFinished: () => completions++,
      );
      run(1);
      run(2);
      expect(camera.playing, isTrue);
      await tester.pump(const Duration(milliseconds: 32));
      expect(camera.playing, isFalse);
      expect(camera.clock.value, 2);
      expect(completions, 1);
      run(3);
      camera.dispose();
      await tester.pump(const Duration(milliseconds: 32));
      expect(completions, 1);
    },
  );
}
