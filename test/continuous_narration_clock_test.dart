import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/document/domain/scene_audio_rules.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/audio_timeline.dart';
import 'package:mbsketch/core/rendering/export_timeline.dart';
import 'package:mbsketch/core/rendering/renderer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('fractional continuous narration keeps every source interval and sample clock across scene returns', () async {
    final input = jsonDecode(
      await File(
        'test/fixtures/audio_timeline/continuous_fractional_scenes.json',
      ).readAsString(),
    ) as Map;
    final art = ArtworkStore();
    addTearDown(art.dispose);
    final project = DoodleProject(
      settings: const ProjectSettings(
        showBrand: false,
        transition: Transition.none,
      ),
      scenes: [
        for (final row in input['scenes'] as List)
          Scene(
            holdDuration: (row['duration'] as num).toDouble(),
            sourceJson: const {
              sceneNarrationGroupKey: 'captured-continuous-clock',
            },
            audioClips: [
              for (final audio in row['audio'])
                SceneAudioClip.fromJson(Map<String, dynamic>.from(audio)),
            ],
          ),
      ],
    );
    final plan = await ProjectPlan.build(project, art);
    final preview = resolveAudioRegions(plan),
        actual = resolveAudioRegions(plan, forExport: true);
    expect(actual, hasLength(8));
    for (final entry in actual.indexed) {
      final expected = preview[entry.$1];
      expect(
        entry.$2.duration,
        closeTo(expected.duration, 1e-9),
        reason: 'No frame boundary may cap original voice samples.',
      );
      expect(entry.$2.start, closeTo(expected.start, 1e-9));
      if (entry.$1 > 0) {
        expect(
          entry.$2.start,
          greaterThanOrEqualTo(
            actual[entry.$1 - 1].start + actual[entry.$1 - 1].duration - 1e-9,
          ),
        );
      }
    }
    expect(
      actual.fold<double>(0, (sum, r) => sum + r.duration),
      closeTo(122.66666666666667, 1e-9),
    );
    expect(exportFrameCount(plan), 3695);
    expect(exportSamples(plan), hasLength(exportFrameCount(plan)));
  });
  test('fractional grouped scenes share intermediate pen and completed preview/export pixels', () async {
    final art = ArtworkStore();
    try {
      const durations = [.157, .173, .149, .161];
      final project = DoodleProject(
        settings: const ProjectSettings(
          videoWidth: 100,
          videoHeight: 100,
          hand: 4,
          showBrand: false,
          transition: Transition.none,
        ),
        scenes: [
          for (final entry in durations.indexed)
            Scene(
              sourceJson: const {sceneNarrationGroupKey: 'fractional-render'},
              graphics: [
                Graphic(
                  svg:
                      '<svg width="100" height="100"><path d="M5 20H95 M5 80H95" stroke="black" stroke-width="3"/><path d="M20 40H80V70H20Z" fill="${entry.$1.isEven ? '#ff0000' : '#0000ff'}"/></svg>',
                  width: 100,
                  height: 100,
                  duration: entry.$2,
                ),
              ],
              audioClips: [
                SceneAudioClip(
                  id: 'voice-${entry.$1}',
                  start: 0,
                  clip: const AudioClip(name: 'original', data: ''),
                  sourceDuration: entry.$2,
                ),
              ],
            ),
        ],
      );
      final plan = await ProjectPlan.build(project, art);
      expect(plan.exportClock.scenes.every((s) => s.continuousNarration), true);
      final renderer = DoodleRenderer(art);
      for (final sample in exportSamples(plan)) {
        final preview = await renderer.frame(
          plan,
          sample.time,
          scale: 1,
          hideHand: sample.hideHand,
        );
        final output = await renderer.frame(
          plan,
          sample.time,
          scale: 1,
          exportSample: sample,
        );
        try {
          expect(
            (await preview.toByteData())!.buffer.asUint8List(),
            (await output.toByteData())!.buffer.asUint8List(),
            reason: 'scene ${sample.sceneIndex}, local ${sample.sceneTime}',
          );
        } finally {
          preview.dispose();
          output.dispose();
        }
      }
    } finally {
      await art.dispose();
    }
  });

  test('manual narration overhang and invalid placements preserve legacy eligibility', () {
    final scene = Scene(
      sourceJson: const {sceneNarrationGroupKey: 'manual'},
      audioClips: [
        SceneAudioClip(
          id: 'voice',
          start: 0,
          clip: const AudioClip(name: 'original', data: ''),
          sourceDuration: 1.01,
        ),
      ],
    );
    expect(completeSceneNarrationGroup(scene, 1), isNull);
    expect(completeSceneNarrationGroup(scene, 1.01), isNotNull);
    expect(
      completeSceneNarrationGroup(
        scene.copyWith(audioClips: [...scene.audioClips, ...scene.audioClips]),
        1.01,
      ),
      isNull,
    );
  });

  test('fractional native narration mixing retains all 5,888,000 source samples exactly once', () async {
    final rows =
        (jsonDecode(
              await File(
                'test/fixtures/audio_timeline/continuous_fractional_scenes.json',
              ).readAsString(),
            ) as Map)['scenes']
            as List;
    final art = ArtworkStore();
    final dir = await Directory.systemTemp.createTemp(
      'continuous-clock-samples-',
    );
    try {
      final project = DoodleProject(
        settings: const ProjectSettings(
          showBrand: false,
          transition: Transition.none,
        ),
        scenes: [
          for (final row in rows)
            Scene(
              holdDuration: (row['duration'] as num).toDouble(),
              sourceJson: const {sceneNarrationGroupKey: 'sample-complete'},
              audioClips: [
                for (final clip in row['audio'])
                  SceneAudioClip.fromJson(Map<String, dynamic>.from(clip)),
              ],
            ),
        ],
      );
      final plan = await ProjectPlan.build(project, art),
          regions = resolveAudioRegions(
            await ProjectPlan.build(project, art),
            forExport: true,
          );
      final sources = <String, Uint8List>{};
      final paths = <String, String>{};
      final expected = BytesBuilder(copy: false);
      for (final scene in project.scenes) {
        for (final clip in scene.audioClips) {
          if (sources.containsKey(clip.clip.name)) continue;
          final count = (clip.sourceDuration * audioMixSampleRate).round(),
              data = ByteData(count * 4);
          final ordinal = sources.length;
          for (var i = 0; i < count; i++) {
            data.setFloat32(
              i * 4,
              (((i * 73 + ordinal * 19) % 65521) / 65521 - .5) * .2,
              Endian.little,
            );
          }
          final bytes = data.buffer.asUint8List();
          sources[clip.clip.name] = bytes;
          expected.add(bytes);
          final path = '${dir.path}/source-$ordinal.f32';
          paths[clip.clip.name] = path;
          await File(path).writeAsBytes(bytes);
        }
      }
      final intervals = <String, List<(int, int)>>{};
      for (final r in regions) {
        intervals.putIfAbsent(r.clip.name, () => []).add((
          (r.trimStart * audioMixSampleRate).round(),
          ((r.trimStart + r.duration) * audioMixSampleRate).round(),
        ));
        expect(r.sampleAccurateTiming, true);
      }
      for (final entry in intervals.entries) {
        final sorted = entry.value..sort((a, b) => a.$1.compareTo(b.$1));
        var end = 0;
        for (final interval in sorted) {
          expect(
            interval.$1,
            end,
            reason: 'No discarded or duplicate sample at a partition.',
          );
          end = interval.$2;
        }
        expect(end, sources[entry.key]!.length ~/ 4);
      }
      final output = '${dir.path}/mixed.f32';
      final result = await Process.run('ffmpeg', [
        '-hide_banner',
        '-loglevel',
        'error',
        '-y',
        '-f',
        'lavfi',
        '-i',
        'anullsrc=r=48000:cl=mono:d=0.01',
        for (final r in regions) ...[
          '-f',
          'f32le',
          '-ar',
          '48000',
          '-ac',
          '1',
          '-i',
          paths[r.clip.name]!,
        ],
        '-filter_complex',
        audioMixFilter(regions),
        '-map',
        '[aout]',
        '-ac',
        '1',
        '-ar',
        '48000',
        '-f',
        'f32le',
        output,
      ]);
      expect(result.exitCode, 0, reason: '${result.stderr}');
      final actual = await File(output).readAsBytes(),
          full = expected.takeBytes();
      expect(full.length ~/ 4, 5888000);
      expect(actual.length, full.length);
      var firstMismatch = -1;
      for (var i = 0; i < actual.length; i++) {
        if (actual[i] != full[i]) {
          firstMismatch = i;
          break;
        }
      }
      expect(
        firstMismatch,
        -1,
        reason: 'Lossless PCM must preserve every source sample, including formerly capped endpoints.',
      );
      expect(exportFrameCount(plan), 3695);
    } finally {
      await art.dispose();
      await dir.delete(recursive: true);
    }
  }, skip: !const bool.fromEnvironment('NATIVE_EXPORT_TEST'));
}
