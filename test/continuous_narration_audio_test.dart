import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/document/domain/scene_audio_rules.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/audio_timeline.dart';
import 'package:mbsketch/core/rendering/timeline.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  DoodleProject project({Object? group}) => DoodleProject(
    settings: const ProjectSettings(
      showBrand: false,
      transition: Transition.none,
    ),
    scenes: [
      for (var i = 0; i < 3; i++)
        Scene(
          id: 'scene-$i',
          sourceJson: {sceneNarrationGroupKey: ?group},
          graphics: [
            Graphic(
              svg: '<svg width="10" height="10"><path d="M0 0L10 10"/></svg>',
              duration: 1,
            ),
          ],
          audioClips: [
            SceneAudioClip(
              id: 'clip-$i',
              start: 0,
              sourceDuration: 1,
              clip: const AudioClip(name: 'voice.wav', data: '', volume: .5),
            ),
          ],
        ),
    ],
  );

  test('continuous narration opts in across scenes; legacy and invalid metadata retain old grouping', () async {
    final art = ArtworkStore();
    try {
      final p = project(group: 'continuous-production');
      final reopened = DoodleProject.decode(p.encode());
      final regions = resolveAudioRegions(
        await ProjectPlan.build(reopened, art),
        forExport: true,
      );
      expect(regions.map((r) => r.mixGroup).toSet(), {
        'narration:continuous-production',
      });
      expect(regions.map((r) => r.start), [0, 1, 2]);
      expect(regions.every((r) => r.clip.volume == .5), isTrue);
      expect(audioMixFilter(regions), contains('normalize=0'));
      expect(audioMixFilter(regions), isNot(contains('normalize=1')));
      for (final group in [null, 17, '', 'x' * (maxNarrationGroupLength + 1)]) {
        final legacy = resolveAudioRegions(
          await ProjectPlan.build(project(group: group), art),
          forExport: true,
        );
        expect(legacy.every((r) => r.mixGroup == null), isTrue);
        expect(audioMixFilter(legacy), contains('normalize=1'));
      }
    } finally {
      await art.dispose();
    }
  });

  test('native continuous narration export preserves level across three scene partitions', () async {
    final dir = await Directory.systemTemp.createTemp('continuous-narration-');
    final art = ArtworkStore();
    try {
      final plan = await ProjectPlan.build(
        project(group: 'continuous-production'),
        art,
      );
      final regions = resolveAudioRegions(plan, forExport: true);
      final path = '${dir.path}/voice.f32';
      final result = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-y',
        '-f',
        'lavfi',
        '-i',
        'anullsrc=r=48000:cl=mono',
        for (var i = 0; i < 3; i++) ...[
          '-f',
          'lavfi',
          '-i',
          'aevalsrc=0.2:s=48000:d=1',
        ],
        '-filter_complex',
        audioMixFilter(regions),
        '-map',
        '[aout]',
        '-t',
        '3',
        '-ac',
        '1',
        '-ar',
        '48000',
        '-f',
        'f32le',
        path,
      ]);
      expect(result.exitCode, 0, reason: '${result.stderr}');
      final bytes = ByteData.sublistView(await File(path).readAsBytes());
      for (final t in [.25, .75, 1.25, 1.75, 2.25, 2.75]) {
        expect(
          bytes.getFloat32((t * 48000).round() * 4, Endian.little),
          closeTo(.1, 1e-6),
          reason: 'Narration volume must not depend on scene count at $t',
        );
      }
    } finally {
      await art.dispose();
      await dir.delete(recursive: true);
    }
  }, skip: !const bool.fromEnvironment('NATIVE_EXPORT_TEST'));
}
