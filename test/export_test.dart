import 'dart:io';
import 'dart:convert';
import 'dart:ui' as ui;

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
  test('Arabic vector artwork exports to transparent ProRes', () async {
    final sandbox = await Directory.systemTemp.createTemp(
      'mbsketch-arabic-export-',
    );
    final previous = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _Paths(sandbox.path);
    final art = ArtworkStore();
    try {
      final plan = await ProjectPlan.build(
        DoodleProject(
          settings: const ProjectSettings(
            hand: 4,
            boardBackground: BoardBackground.transparent,
          ),
          scenes: [
            Scene(
              graphics: [
                Graphic(
                  text: 'السَّلَامُ عَلَيْكُمْ',
                  fontSize: 64,
                  width: 650,
                  height: 160,
                  x: 100,
                  y: 140,
                  duration: .2,
                ),
              ],
            ),
          ],
        ),
        art,
      );
      final bytes = await ExportService().proRes(
        plan,
        DoodleRenderer(art),
        (_) {},
      );
      final file = File('artifacts/arabic-transparent.mov');
      await file.writeAsBytes(bytes);
      final result = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-sseof',
        '-0.1',
        '-i',
        file.path,
        '-frames:v',
        '1',
        '-y',
        'artifacts/arabic-export-frame.png',
      ]);
      expect(result.exitCode, 0, reason: result.stderr.toString());
      final codec = await ui.instantiateImageCodec(
        await File('artifacts/arabic-export-frame.png').readAsBytes(),
      );
      final exported = (await codec.getNextFrame()).image;
      final sample = exportSamples(plan).last;
      final reference = await DoodleRenderer(art).frame(
        plan,
        sample.time,
        hideHand: sample.hideHand,
        exportSample: sample,
      );
      try {
        final actual = (await exported.toByteData())!.buffer.asUint8List();
        final expected = (await reference.toByteData())!.buffer.asUint8List();
        expect(actual.length, expected.length);
        var ink = 0, overlap = 0, alphaError = 0;
        for (var i = 3; i < actual.length; i += 4) {
          alphaError += (actual[i] - expected[i]).abs();
          if (expected[i] >= 128) {
            ink++;
            if (actual[i] >= 128) overlap++;
          }
        }
        expect(ink, greaterThan(1000));
        expect(overlap / ink, greaterThan(.99));
        expect(alphaError / (actual.length / 4), lessThan(1));
      } finally {
        exported.dispose();
        reference.dispose();
        codec.dispose();
      }
    } finally {
      await art.dispose();
      PathProviderPlatform.instance = previous;
      await sandbox.delete(recursive: true);
    }
  }, skip: !const bool.fromEnvironment('NATIVE_EXPORT_TEST'));
  test(
    'ProRes MOV preserves transparent and semitransparent pixels',
    () async {
      final sandbox = await Directory.systemTemp.createTemp(
        'mbsketch-prores-test-',
      );
      final previous = PathProviderPlatform.instance;
      PathProviderPlatform.instance = _Paths(sandbox.path);
      final art = ArtworkStore();
      try {
        final plan = await ProjectPlan.build(
          DoodleProject(
            settings: const ProjectSettings(
              hand: 4,
              boardBackground: BoardBackground.transparent,
            ),
            scenes: [
              Scene(
                graphics: [
                  Graphic(
                    svg: '<svg width="100" height="100"><rect width="100" height="100" fill="red" fill-opacity=".5"/></svg>',
                    x: 100,
                    y: 100,
                    duration: 0,
                  ),
                  Graphic(
                    svg: '<svg width="10" height="10"><path d="M0 0L10 10" stroke="blue"/></svg>',
                    x: 400,
                    duration: .1,
                  ),
                ],
              ),
            ],
          ),
          art,
        );
        final bytes = await ExportService().proRes(
          plan,
          DoodleRenderer(art),
          (_) {},
        );
        final file = File('artifacts/transparent-prores-smoke.mov');
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes);
        final probe = await Process.run('ffprobe', [
          '-v',
          'error',
          '-show_entries',
          'stream=codec_name,profile,pix_fmt,width,height,nb_frames',
          '-of',
          'json',
          file.path,
        ]);
        expect(probe.exitCode, 0);
        final stream =
            (jsonDecode(probe.stdout as String)['streams'] as List).first;
        expect(stream['codec_name'], 'prores');
        expect(stream['profile'], '4444');
        expect(stream['pix_fmt'].toString(), startsWith('yuva444'));
        expect(stream['width'], 1920);
        expect(stream['height'], 1080);
        expect(stream['nb_frames'], '18');
        final decoded = await Process.run('ffmpeg', [
          '-v',
          'error',
          '-i',
          file.path,
          '-frames:v',
          '1',
          '-pix_fmt',
          'rgba',
          '-f',
          'rawvideo',
          'pipe:1',
        ], stdoutEncoding: null);
        expect(decoded.exitCode, 0, reason: '${decoded.stderr}');
        final frame = decoded.stdout as List<int>;
        expect(frame[(600 * 1920 + 600) * 4 + 3], 0);
        final pixel = (300 * 1920 + 300) * 4;
        expect(frame[pixel], greaterThan(245));
        expect(frame[pixel + 1], lessThan(10));
        expect(frame[pixel + 3], closeTo(128, 2));
        expect(
          Directory('${sandbox.path}/mbsketch-exports').listSync(),
          isEmpty,
        );
      } finally {
        await art.dispose();
        PathProviderPlatform.instance = previous;
        await sandbox.delete(recursive: true);
      }
    },
    skip: !const bool.fromEnvironment('NATIVE_EXPORT_TEST'),
    timeout: const Timeout(Duration(minutes: 2)),
  );
  test(
    'cancelling export stops frame production and removes the staging session',
    () async {
      final sandbox = await Directory.systemTemp.createTemp(
        'mbsketch-cancel-test-',
      );
      final previous = PathProviderPlatform.instance;
      PathProviderPlatform.instance = _Paths(sandbox.path);
      final art = ArtworkStore();
      try {
        final plan = await ProjectPlan.build(
          DoodleProject(
            scenes: [
              Scene(graphics: [Graphic(text: 'Cancel export', duration: 10)]),
            ],
          ),
          art,
        );
        final exporter = ExportService();
        var delivered = 0;
        await expectLater(
          exporter.mp4(plan, DoodleRenderer(art), (_) {
            delivered++;
            if (delivered == 2) exporter.cancelled = true;
          }),
          throwsA(isA<ExportCancelled>()),
        );
        expect(delivered, lessThan(5));
        expect(
          Directory('${sandbox.path}/mbsketch-exports').listSync(),
          isEmpty,
        );
      } finally {
        await art.dispose();
        PathProviderPlatform.instance = previous;
        await sandbox.delete(recursive: true);
      }
    },
    skip: !const bool.fromEnvironment('NATIVE_EXPORT_TEST'),
    timeout: const Timeout(Duration(seconds: 30)),
  );
  test(
    'FFmpeg export creates missing cache root and produces exact frame count',
    () async {
      final sandbox = await Directory.systemTemp.createTemp('mbsketch-test-');
      final original = PathProviderPlatform.instance;
      PathProviderPlatform.instance = _Paths('${sandbox.path}/missing-cache');
      final art = ArtworkStore();
      try {
        final project = DoodleProject(
          settings: const ProjectSettings(hand: 4),
          scenes: [
            Scene(
              graphics: [
                Graphic(
                  svg: '<svg width="100" height="100"><path d="M10 10 L90 90" stroke="black"/></svg>',
                  duration: 1,
                ),
              ],
            ),
          ],
        );
        final plan = await ProjectPlan.build(project, art);
        final exporter = ExportService();
        final bytes = await exporter.mp4(plan, DoodleRenderer(art), (_) {});
        final file = File('artifacts/export-smoke.mp4');
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes);
        final result = await Process.run('/opt/homebrew/bin/ffprobe', [
          '-v',
          'error',
          '-show_entries',
          'stream=codec_name,width,height,r_frame_rate,nb_frames',
          '-of',
          'json',
          file.path,
        ]);
        expect(result.exitCode, 0);
        final stream =
            (jsonDecode(result.stdout as String)['streams'] as List).first;
        expect(stream['codec_name'], 'h264');
        expect(stream['width'], 1920);
        expect(stream['height'], 1080);
        expect(stream['r_frame_rate'], '30/1');
        expect(stream['nb_frames'], '45');
        expect(
          Directory('${sandbox.path}/missing-cache/mbsketch-exports')
              .listSync(),
          isEmpty,
        );
      } finally {
        await art.dispose();
        PathProviderPlatform.instance = original;
        await sandbox.delete(recursive: true);
      }
    },
    skip: !const bool.fromEnvironment('NATIVE_EXPORT_TEST'),
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
