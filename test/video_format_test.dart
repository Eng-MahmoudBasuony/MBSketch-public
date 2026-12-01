import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/export_timeline.dart';
import 'package:mbsketch/core/rendering/audio_timeline.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('legacy dimensions and clock remain unchanged; output resolution does not move artwork', () {
    for (var aspect = 0; aspect < 3; aspect++) {
      final old = ProjectSettings.fromJson({'AspectRatio': aspect});
      expect(old.videoRate, VideoRate.standard);
      expect(old.outputSize, old.size * 2);
      expect(ProjectSettings.fromJson(old.toJson()).size, old.size);
    }
    const hd = ProjectSettings();
    final uhd = hd.copyWith(videoWidth: 3840, videoHeight: 2160);
    expect(uhd.size, hd.size);
    expect(uhd.copyWith(aspect: 1).size, const ProjectSettings(aspect: 1).size);
    final restored = ProjectSettings.fromJson(
      uhd
          .copyWith(
            videoRate: VideoRate.ntsc30,
            movCodec: MovCodec.hq,
            audioChannels: 1,
            audioSampleRate: 96000,
            startTimecode: '01:00:00:00',
          )
          .toJson(),
    );
    expect(restored.videoRate.ffmpeg, '30000/1001');
    expect(restored.movCodec, MovCodec.hq);
    expect(restored.audioSampleRate, 96000);
    expect(restored.startTimecode, '01:00:00:00');
    expect(
      ProjectSettings.fromJson({'VideoWidth': 1919, 'VideoHeight': 1080})
          .outputSize,
      hd.outputSize,
    );
    expect(validVideoDimensions(8192, 8192), false);
    expect(validTimecode('00:00:00:24', VideoRate.film), false);
    expect(validTimecode('01:20:59:23', VideoRate.ntsc24), true);
  });
  test(
    'all clocks share sample count, completed scene, transition and audio hold',
    () async {
      final store = ArtworkStore();
      for (final rate in VideoRate.values) {
        final plan = await ProjectPlan.build(
          DoodleProject(
            settings: ProjectSettings(
              videoRate: rate,
              transition: Transition.crossfade,
            ),
            scenes: [
              for (var i = 0; i < 2; i++)
                Scene(
                  voiceover: AudioClip(data: '', name: 'voice'),
                  graphics: [
                    Graphic(
                      svg: '<svg width="10" height="10"><path d="M1 1L9 9" stroke="black"/></svg>',
                      duration: .37,
                    ),
                  ],
                ),
            ],
          ),
          store,
        );
        final samples = exportSamples(plan);
        expect(samples.length, exportFrameCount(plan));
        final audio = resolveAudioRegions(plan, forExport: true);
        expect(
          audio.last.start + audio.last.duration,
          closeTo(samples.length / rate.fps, 1e-9),
        );
        expect(samples.last.sceneTime, plan.segments.last.plan.duration);
        expect(
          samples.where((s) => s.hideHand).length,
          referenceRound(rate.fps * .5),
        );
      }
      store.dispose();
    },
  );
}
