import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/export_timeline.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/platform/export/desktop_export_file_delivery.dart';
import 'package:mbsketch/core/media/export_service.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class _Paths extends PathProviderPlatform {
  _Paths(this.path);
  final String path;
  @override
  Future<String?> getTemporaryPath() async => path;
}

Future<List<int>> _decode(String path, {required bool audio}) async {
  final result = await Process.run('ffmpeg', [
    '-v',
    'error',
    '-i',
    path,
    if (audio) ...[
      '-vn',
      '-f',
      's16le',
      '-acodec',
      'pcm_s16le',
    ] else ...[
      '-an',
      '-pix_fmt',
      'rgba',
      '-f',
      'rawvideo',
    ],
    'pipe:1',
  ], stdoutEncoding: null);
  expect(result.exitCode, 0, reason: '${result.stderr}');
  return result.stdout as List<int>;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final format in ['mp4', 'mov']) {
    test(
      'native $format artifact matches compatibility video/audio and owns staging until delivered',
      () async {
        final temp = await Directory.systemTemp.createTemp(
          'mbsketch-native-artifact-',
        );
        final previous = PathProviderPlatform.instance;
        PathProviderPlatform.instance = _Paths(temp.path);
        final store = ArtworkStore();
        try {
          final tone = File('${temp.path}/tone.wav');
          final generated = await Process.run('ffmpeg', [
            '-v',
            'error',
            '-f',
            'lavfi',
            '-i',
            'sine=frequency=440:duration=0.6',
            '-y',
            tone.path,
          ]);
          expect(generated.exitCode, 0);
          final plan = await ProjectPlan.build(
            DoodleProject(
              settings: const ProjectSettings(
                videoWidth: 320,
                videoHeight: 180,
                hand: 4,
              ),
              music: AudioClip(
                name: 'tone.wav',
                data: base64Encode(await tone.readAsBytes()),
              ),
              scenes: [
                Scene(
                  graphics: [
                    Graphic(
                      svg: '<svg width="100" height="100"><path d="M10 10L90 90" stroke="#2878cc" stroke-width="6"/></svg>',
                      duration: .1,
                    ),
                  ],
                ),
              ],
            ),
            store,
          );
          final renderer = DoodleRenderer(store);
          final artifact = await ExportService().artifact(
            plan,
            renderer,
            (_) {},
            format: format,
          );
          expect(artifact.bytes, isNull);
          final path = artifact.filePath!;
          expect(await File(path).exists(), isTrue);
          final delivered = File('${temp.path}/saved.$format');
          await copyExportFile(source: File(path), destination: delivered);
          expect(await File(path).exists(), isTrue);
          final baseline = File('${temp.path}/baseline.$format');
          final compatibility = format == 'mp4'
              ? await ExportService().mp4(plan, renderer, (_) {})
              : await ExportService().proRes(plan, renderer, (_) {});
          await baseline.writeAsBytes(compatibility);
          final probe = await Process.run('ffprobe', [
            '-v',
            'error',
            '-show_entries',
            'stream=codec_name,width,height,nb_frames',
            '-of',
            'json',
            delivered.path,
          ]);
          expect(probe.exitCode, 0);
          final streams =
              (jsonDecode(probe.stdout as String)['streams'] as List);
          final video = streams.singleWhere(
            (stream) => stream['width'] != null,
          );
          expect(video['codec_name'], format == 'mp4' ? 'h264' : 'prores');
          expect(video['width'], 320);
          expect(video['height'], 180);
          expect(video['nb_frames'], '${exportFrameCount(plan)}');
          expect(
            streams.any(
              (stream) =>
                  stream['codec_name'] ==
                  (format == 'mp4' ? 'aac' : 'pcm_s16le'),
            ),
            isTrue,
          );
          expect(
            await _decode(delivered.path, audio: false),
            await _decode(baseline.path, audio: false),
          );
          expect(
            await _decode(delivered.path, audio: true),
            await _decode(baseline.path, audio: true),
          );
          await artifact.dispose();
          expect(await File(path).exists(), isFalse);
          expect(
            await Directory('${temp.path}/mbsketch-exports').list().toList(),
            isEmpty,
          );
        } finally {
          await store.dispose();
          PathProviderPlatform.instance = previous;
          await temp.delete(recursive: true);
        }
      },
      skip: !const bool.fromEnvironment('NATIVE_EXPORT_TEST'),
      timeout: const Timeout(Duration(minutes: 2)),
    );
  }
}
