import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/export_timeline.dart';
import 'package:mbsketch/core/media/export_service.dart';

class _Paths extends PathProviderPlatform {
  _Paths(this.path);
  final String path;
  @override
  Future<String?> getTemporaryPath() async => path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('encoded files retain exact rates, ProRes profiles, audio and dimensions', () async {
    final dir = await Directory.systemTemp.createTemp('mbsketch-video-format-');
    final old = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _Paths(dir.path);
    final store = ArtworkStore();
    try {
      final wav = '${dir.path}/voice.wav';
      final gen = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-f',
        'lavfi',
        '-i',
        'sine=frequency=440:sample_rate=48000:duration=1',
        '-y',
        wav,
      ]);
      expect(gen.exitCode, 0);
      final data = base64Encode(await File(wav).readAsBytes());
      final cases = [
        for (final r in VideoRate.values) (r, null),
        for (final c in MovCodec.values) (VideoRate.ntsc30, c),
      ];
      for (final (rate, codec) in cases) {
        final settings = ProjectSettings(
          videoWidth: 128,
          videoHeight: 72,
          videoRate: rate,
          movCodec: codec ?? MovCodec.alpha,
          audioChannels: 1,
          audioSampleRate: codec == null ? 44100 : 96000,
          startTimecode: '01:00:00:00',
        );
        final plan = await ProjectPlan.build(
          DoodleProject(
            settings: settings,
            music: AudioClip(name: 'tone', data: data),
            scenes: [
              Scene(
                graphics: [
                  Graphic(
                    svg: '<svg width="10" height="10"><path d="M1 1L9 9" stroke="black"/></svg>',
                    duration: .15,
                  ),
                ],
              ),
            ],
          ),
          store,
        );
        final service = ExportService(), renderer = DoodleRenderer(store);
        final bytes = codec == null
            ? await service.mp4(plan, renderer, (_) {})
            : await service.proRes(plan, renderer, (_) {});
        final path =
            '${dir.path}/${rate.name}-${codec?.name}.${codec == null ? 'mp4' : 'mov'}';
        await File(path).writeAsBytes(bytes);
        await Directory('artifacts/video-format').create(recursive: true);
        await File(
          'artifacts/video-format/${rate.name}-${codec?.name}.${codec == null ? 'mp4' : 'mov'}',
        ).writeAsBytes(bytes);
        final probe = await Process.run('ffprobe', [
          '-v',
          'error',
          '-show_streams',
          '-of',
          'json',
          path,
        ]);
        expect(probe.exitCode, 0, reason: probe.stderr.toString());
        final streams = (jsonDecode(probe.stdout as String)['streams'] as List)
            .cast<Map<String, dynamic>>();
        final video = streams.firstWhere((s) => s['codec_type'] == 'video');
        final audio = streams.firstWhere((s) => s['codec_type'] == 'audio');
        expect(video['width'], 128);
        expect(video['height'], 72);
        expect(video['r_frame_rate'], rate.ffmpeg);
        expect(int.parse(video['nb_frames'] as String), exportFrameCount(plan));
        expect(video['tags']['timecode'], '01:00:00:00');
        expect(audio['channels'], 1);
        expect(audio['sample_rate'], codec == null ? '44100' : '96000');
        expect(
          video['codec_name'],
          codec == null
              ? 'h264'
              : codec == MovCodec.uncompressed
              ? 'v210'
              : 'prores',
        );
        if (codec != null) {
          if (codec != MovCodec.uncompressed) {
            expect(video['profile'], switch (codec) {
              MovCodec.lt => 'LT',
              MovCodec.standard => 'Standard',
              MovCodec.hq => 'HQ',
              MovCodec.alpha => '4444',
              MovCodec.xq => 'XQ',
              MovCodec.uncompressed => throw StateError('No ProRes profile'),
            });
          }
          expect(video['color_space'], 'bt709');
        }
      }
    } finally {
      store.dispose();
      PathProviderPlatform.instance = old;
      await dir.delete(recursive: true);
    }
  }, timeout: const Timeout(Duration(minutes: 3)));
}
