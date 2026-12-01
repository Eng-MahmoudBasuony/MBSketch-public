import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/document/domain/export_destination.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/features/output_variants/domain/output_composition.dart';
import 'package:mbsketch/features/platform_export/data/export_delivery.dart';
import 'package:mbsketch/core/media/export_service.dart';

import 'support/export_probe.dart';

class _Paths extends PathProviderPlatform {
  _Paths(this.path);
  final String path;
  @override
  Future<String?> getTemporaryPath() async => path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('all destination policies produce native H264 SDR output at the delivery dimensions', () async {
    final directory = await Directory.systemTemp.createTemp('platform-export-');
    final previous = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _Paths(directory.path);
    final art = ArtworkStore();
    try {
      final tone = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-f',
        'lavfi',
        '-i',
        'sine=frequency=440:duration=0.3',
        '-y',
        '${directory.path}/tone.wav',
      ]);
      expect(tone.exitCode, 0);
      final audio = AudioClip(
        name: 'tone.wav',
        data: base64Encode(
          await File('${directory.path}/tone.wav').readAsBytes(),
        ),
      );
      final source = DoodleProject(
        settings: const ProjectSettings(showBrand: false, hand: 4),
        scenes: [
          Scene(
            voiceover: audio,
            graphics: [
              Graphic(
                text: 'English العربية',
                width: 200,
                height: 100,
                duration: .2,
              ),
            ],
          ),
        ],
      );
      final project = source.copyWith(
        outputVariants: [fitOutput(source, 1080, 1920)],
      );
      for (final destination in ExportDestination.all) {
        final derived = resolveDeliveries(project, [
          destination,
        ], .2).single.project(project);
        final plan = await ProjectPlan.build(derived, art);
        final bytes = await ExportService().mp4(
          plan,
          DoodleRenderer(art),
          (_) {},
          encoding: destination.encoding(project.settings),
        );
        final file = File('${directory.path}/${destination.id}.mp4');
        await file.writeAsBytes(bytes);
        final probeArguments = [
          '-v',
          'error',
          '-show_entries',
          'stream=codec_name,profile,pix_fmt,width,height,color_space,color_transfer,color_primaries,r_frame_rate,sample_rate,channels',
          '-of',
          'json',
          file.path,
        ];
        final probe = await Process.run('ffprobe', probeArguments);
        await retainExportProbeEvidence(
          file,
          name: 'platform-${destination.id}',
          probeArguments: probeArguments,
          probe: probe,
          h264: true,
        );
        expect(probe.exitCode, 0, reason: probe.stderr.toString());
        // ffprobe 8 can merge correct H.264 VUI over unspecified MP4 colr
        // values; check the actual container independently of probe version.
        expect(mp4AvcColorDescriptions(bytes), [
          (primaries: 1, transfer: 1, matrix: 1, fullRange: false),
        ]);
        final video =
            (jsonDecode(probe.stdout as String)['streams'] as List).first;
        expect(video['codec_name'], 'h264');
        expect(video['profile'], 'High');
        expect(video['pix_fmt'], 'yuv420p');
        expect(video['width'], destination.width);
        expect(video['height'], destination.height);
        expect(video['color_space'], 'bt709', reason: '${probe.stdout}');
        expect(video['color_transfer'], 'bt709', reason: '${probe.stdout}');
        expect(video['color_primaries'], 'bt709');
        expect(video['r_frame_rate'], '30/1');
        final sound = (jsonDecode(probe.stdout as String)['streams'] as List)
            .singleWhere((s) => s['codec_name'] == 'aac');
        expect(sound['sample_rate'], '48000');
        expect(sound['channels'], 2);
      }
    } finally {
      await art.dispose();
      PathProviderPlatform.instance = previous;
      await directory.delete(recursive: true);
    }
  }, skip: !const bool.fromEnvironment('NATIVE_EXPORT_TEST'));
}
