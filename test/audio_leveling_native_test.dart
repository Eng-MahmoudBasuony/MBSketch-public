import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/media/export_service.dart';
import 'package:mbsketch/features/audio_leveling/data/loudness_engine.dart';

class _Paths extends PathProviderPlatform {
  _Paths(this.path);
  final String path;
  @override
  Future<String?> getTemporaryPath() async => path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('real FFmpeg raises/reduces loudness, limits peaks, preserves trim clocks, and reuses measurements', () async {
    final directory = await Directory.systemTemp.createTemp(
      'mbsketch-leveling-test-',
    );
    final engine = LocalLoudnessEngine();
    addTearDown(() async {
      await engine.close();
      await directory.delete(recursive: true);
    });
    final evidence = <String, dynamic>{};
    AudioClip? exportExample;
    for (final sample in [('quiet', .04), ('loud', .8)]) {
      final input = '${directory.path}/${sample.$1}.wav';
      final generated = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-f',
        'lavfi',
        '-i',
        'sine=frequency=220:sample_rate=48000:duration=8',
        '-af',
        'volume=${sample.$2 * 8}',
        '-ac',
        '2',
        '-y',
        input,
      ]);
      expect(generated.exitCode, 0, reason: generated.stderr.toString());
      final original = AudioClip(
        name: '${sample.$1}.m4a',
        data: base64Encode(await File(input).readAsBytes()),
        trimStart: 1,
        trimEnd: 6,
        volume: .8,
      );
      final audio = SceneAudioClip(
        id: sample.$1,
        clip: original,
        start: 12,
        sourceDuration: 8,
      );
      final before = await engine.measure(audio);
      expect(await engine.measure(audio), same(before));
      final output = await engine.render(audio, -16, before);
      final after = await engine.measure(audio.copyWith(clip: output));
      exportExample ??= output;
      expect(
        after.matches(-16),
        true,
        reason: '${sample.$1}: I=${after.integrated} TP=${after.truePeak}',
      );
      expect(output.beforeLeveling, same(original));
      expect(output.trimStart, 1);
      expect(output.trimEnd, 6);
      expect(output.name, original.name);
      expect(output.volume, 1);
      final changedVolume = audio.copyWith(
        clip: AudioClip.fromJson({...original.toJson(), 'volume': .4}),
      );
      final changed = await engine.measure(changedVolume);
      expect(changed, same(await engine.measure(changedVolume)));
      expect(changed.integrated!, closeTo(before.integrated! - 6.02, .1));
      final file = File('${directory.path}/${sample.$1}-after.wav');
      await file.writeAsBytes(base64Decode(output.data));
      final probe = await Process.run('ffprobe', [
        '-v',
        'error',
        '-show_entries',
        'format=duration',
        '-of',
        'json',
        file.path,
      ]);
      expect(
        double.parse((jsonDecode(probe.stdout)['format'] as Map)['duration']),
        closeTo(8, 1 / 48000),
      );
      evidence[sample.$1] = {
        'beforeLUFS': before.integrated,
        'afterLUFS': after.integrated,
        'afterTruePeak': after.truePeak,
      };
    }
    final spikes = '${directory.path}/peaks.wav';
    final generated = await Process.run('ffmpeg', [
      '-v',
      'error',
      '-f',
      'lavfi',
      '-i',
      "aevalsrc=exprs='0.025*sin(2*PI*220*t)+if(between(mod(t,1),0.01,0.015),0.85,0)':s=48000:d=8",
      '-ac',
      '2',
      '-y',
      spikes,
    ]);
    expect(generated.exitCode, 0, reason: generated.stderr.toString());
    final spike = SceneAudioClip(
      id: 'spikes',
      start: 0,
      sourceDuration: 8,
      clip: AudioClip(
        name: 'peaks.wav',
        data: base64Encode(await File(spikes).readAsBytes()),
      ),
    );
    final before = await engine.measure(spike);
    final leveled = await engine.render(spike, -16, before);
    final after = await engine.measure(spike.copyWith(clip: leveled));
    expect(
      after.matches(-16),
      true,
      reason: 'peaks: I=${after.integrated} TP=${after.truePeak}',
    );
    evidence['peaks'] = {
      'beforeLUFS': before.integrated,
      'beforeTruePeak': before.truePeak,
      'afterLUFS': after.integrated,
      'afterTruePeak': after.truePeak,
    };
    final previousPaths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _Paths(directory.path);
    final art = ArtworkStore();
    try {
      final project = DoodleProject(
        settings: const ProjectSettings(
          videoWidth: 64,
          videoHeight: 36,
          hand: 4,
        ),
        scenes: [
          Scene(
            holdDuration: 6,
            audioClips: [
              SceneAudioClip(
                id: 'exported',
                clip: exportExample!,
                start: .25,
                sourceDuration: 8,
              ),
            ],
          ),
        ],
      );
      final plan = await ProjectPlan.build(project, art);
      final bytes = await ExportService().mp4(
        plan,
        DoodleRenderer(art),
        (_) {},
      );
      final video = File('${directory.path}/export.mp4');
      await video.writeAsBytes(bytes);
      final extracted = File('${directory.path}/exported-voice.wav');
      final decode = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-ss',
        '0.25',
        '-i',
        video.path,
        '-t',
        '5',
        '-ar',
        '48000',
        '-ac',
        '2',
        '-y',
        extracted.path,
      ]);
      expect(decode.exitCode, 0, reason: decode.stderr.toString());
      final exported = await engine.measure(
        SceneAudioClip(
          id: 'exported',
          start: 0,
          sourceDuration: 5,
          clip: AudioClip(
            name: 'export.wav',
            data: base64Encode(await extracted.readAsBytes()),
          ),
        ),
      );
      expect(exported.integrated, isNotNull);
      expect(exported.integrated!, closeTo(-16, .5));
      evidence['export'] = {
        'LUFS': exported.integrated,
        'truePeak': exported.truePeak,
        'codec': 'AAC in MP4',
      };
    } finally {
      PathProviderPlatform.instance = previousPaths;
      await art.dispose();
    }
    final root = await Directory('artifacts/audio-leveling')
        .create(recursive: true);
    await File('${root.path}/synthetic-measurements.json')
        .writeAsString(const JsonEncoder.withIndent('  ').convert(evidence));
  }, skip: !const bool.fromEnvironment('NATIVE_EXPORT_TEST'));
}
