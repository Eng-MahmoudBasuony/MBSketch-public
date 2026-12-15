import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/audio_timeline.dart';
import 'package:mbsketch/features/video_annotation/domain/audio/video_audio_plan.dart';
import 'package:mbsketch/features/video_annotation/domain/video_annotation_document.dart';
import 'package:mbsketch/features/video_annotation/domain/video_source.dart';

VideoAnnotationDocument fixture({bool original = true, double volume = .5}) =>
    VideoAnnotationDocument(
      id: 'document',
      title: 'شرح',
      source: VideoSource(
        path: '/recording.mov',
        fingerprint: 'video',
        width: 1920,
        height: 1080,
        duration: const Duration(seconds: 10),
        hasAudio: original,
        frameTimes: [Duration.zero],
      ),
      originalAudioVolume: volume,
      audio: [
        for (var i = 0; i < 2; i++)
          VideoAudioPlacement(
            id: 'clip-$i',
            clip: AudioClip(
              name: 'voice',
              data: 'AQ==',
              trimStart: 1,
              trimEnd: 3,
              volume: .7,
            ),
            start: Duration(seconds: 2 + i * 3),
            sourceDuration: const Duration(seconds: 4),
          ),
      ],
    );
void main() {
  test('unqualified drawing-gated audio is reported rather than played continuously', () {
    final current = fixture();
    final old = current.audio.first;
    final document = current.copyWith(
      audio: [
        VideoAudioPlacement(
          id: old.id,
          clip: AudioClip(
            name: old.clip.name,
            data: old.clip.data,
            volume: old.clip.volume,
            trimStart: old.clip.trimStart,
            trimEnd: old.clip.trimEnd,
            drawingOnly: true,
          ),
          start: old.start,
          sourceDuration: old.sourceDuration,
        ),
      ],
    );
    expect(() => VideoAudioPlan.prepare(document), throwsUnsupportedError);
    final windows = <(double, double)>[(1.0, 2.5), (3.0, 5.0)];
    final gated = VideoAudioPlan.prepare(
      document,
      drawingWindows: windows,
    ).inputs.last.region;
    expect(gated.drawingWindows, [(0.0, .5), (1.0, 2.0)]);
    windows.clear();
    expect(gated.gain(.25), 1);
    expect(gated.gain(.75), 0);
    expect(gated.filter(1), contains('eval=frame'));
    expect(
      VideoAudioPlan.prepare(
        document,
        drawingWindows: [],
      ).inputs.last.region.gain(.25),
      0,
    );
    for (final invalid in <List<(double, double)>>[
      [(0, double.nan)],
      [(2, 1)],
      [(1, 3), (2, 4)],
      [(0, 11)],
    ]) {
      expect(
        () => VideoAudioPlan.prepare(document, drawingWindows: invalid),
        throwsArgumentError,
      );
    }
  });
  test('trim, placement, gain and sequential narration retain shared mixer semantics', () {
    final document = fixture(), plan = VideoAudioPlan.prepare(fixture());
    final original = plan.inputs.first;
    expect(original.externalPath, '/recording.mov');
    expect(original.region.clip.volume, .5);
    expect(original.region.duration, 10);
    expect(original.region.sourceTime(1), 1);
    expect(plan.inputs[1].region.start, 2);
    expect(plan.inputs[1].region.duration, 2);
    expect(plan.inputs[1].region.sourceTime(2.5), 1.5);
    expect(plan.inputs[2].region.mixGroup, plan.inputs[1].region.mixGroup);
    expect(
      plan.filter,
      audioMixFilter(plan.inputs.map((input) => input.region).toList()),
    );
    expect(plan.filter, contains('normalize=0'));
    expect(plan.filter, contains('normalize=1'));
    expect(document.originalAudioVolume, .5);
    expect(document.audio.first.clip.volume, .7);
  });
  test('muted or silent original adds no empty input; overflow is reported instead of truncated', () {
    for (final document in [fixture(volume: 0), fixture(original: false)]) {
      final plan = VideoAudioPlan.prepare(document);
      expect(plan.inputs.length, 2);
      expect(plan.inputs.every((input) => input.externalPath == null), isTrue);
      expect(plan.filter, isNot(contains('normalize=1')));
    }
    final document = fixture();
    final overflowing = document.copyWith(
      audio: [
        VideoAudioPlacement(
          id: 'overflow',
          clip: document.audio.first.clip,
          start: const Duration(seconds: 9),
          sourceDuration: const Duration(seconds: 4),
        ),
      ],
    );
    expect(() => VideoAudioPlan.prepare(overflowing), throwsStateError);
    expect(overflowing.audio.single.start, const Duration(seconds: 9));
  });
}
