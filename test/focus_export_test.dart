import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/export_timeline.dart';
import 'package:mbsketch/core/media/export_service.dart';
import 'package:mbsketch/features/focus/domain/focus_effect.dart';

import 'support/export_probe.dart';

class _Paths extends PathProviderPlatform {
  _Paths(this.path);
  final String path;
  @override
  Future<String?> getTemporaryPath() async => path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final multi in [false, true]) {
    test(
      'encoded ${multi ? 'multi' : 'single'} focus MOV retains camera motion, alpha and original full export length',
      () async {
        final dir = await Directory.systemTemp.createTemp(
          'mbsketch-focus-export-',
        );
        final previous = PathProviderPlatform.instance;
        PathProviderPlatform.instance = _Paths(dir.path);
        final store = ArtworkStore();
        try {
          final settings = ProjectSettings(
            videoWidth: 128,
            videoHeight: 72,
            hand: 4,
            boardBackground: BoardBackground.transparent,
          );
          final target = Graphic(
            id: 'focus-target',
            svg: '<svg width="100" height="70"><rect width="100" height="70" fill="#8647c9"/></svg>',
            x: 200,
            y: 110,
            width: 100,
            height: 70,
            rotation: .2,
            duration: 0,
          );
          final scene = Scene(
            graphics: [
              target,
              if (multi)
                target.copyWith(id: 'second', x: 700, y: 300, rotation: -.5),
            ],
          );
          final effect = FocusEffect.selection(
            id: 'focus',
            targetIds: [target.id, if (multi) 'second'],
            start: .1,
            transition: .2,
            hold: .2,
            padding: .5,
            returnDuration: .25,
          );
          final project = DoodleProject(
            settings: settings,
            scenes: [scene.copyWith(cameras: effect.compile(scene, settings))],
          );
          final plan = await ProjectPlan.build(
            DoodleProject.decode(project.encode()),
            store,
          );
          final renderer = DoodleRenderer(store);
          final file = File('${dir.path}/focus.mov');
          await file.writeAsBytes(
            await ExportService().proRes(plan, renderer, (_) {}),
          );
          final probeArguments = [
            '-v',
            'error',
            '-select_streams',
            'v:0',
            '-show_entries',
            'stream=codec_type,nb_frames',
            '-of',
            'json',
            file.path,
          ];
          final probe = await Process.run('ffprobe', probeArguments);
          await retainExportProbeEvidence(
            file,
            name: multi ? 'focus-multi' : 'focus-single',
            probeArguments: probeArguments,
            probe: probe,
          );
          expect(probe.exitCode, 0, reason: '${probe.stderr}');
          expect(
            exportedVideoFrameCount(probe.stdout as String),
            exportFrameCount(plan),
            reason: '${probe.stdout}',
          );
          final samples = exportSamples(plan);
          for (final frameIndex in [0, 6, 12, 20]) {
            final sample = samples[frameIndex];
            final image = await renderer.frame(
              plan,
              sample.time,
              hideHand: true,
              scale: settings.outputSize.width / settings.size.width,
              exportSample: sample,
            );
            try {
              final expected = (await image.toByteData(
                format: ui.ImageByteFormat.rawRgba,
              ))!.buffer.asUint8List();
              final decoded = await Process.run('ffmpeg', [
                '-v',
                'error',
                '-i',
                file.path,
                '-vf',
                'select=eq(n\\,$frameIndex)',
                '-frames:v',
                '1',
                '-pix_fmt',
                'rgba',
                '-f',
                'rawvideo',
                'pipe:1',
              ], stdoutEncoding: null);
              expect(decoded.exitCode, 0, reason: '${decoded.stderr}');
              final actual = decoded.stdout as List<int>;
              expect(actual.length, expected.length);
              var alphaError = 0, colorError = 0, colorCount = 0;
              for (var i = 0; i < actual.length; i += 4) {
                alphaError += (actual[i + 3] - expected[i + 3]).abs();
                if (expected[i + 3] > 240 && actual[i + 3] > 240) {
                  for (var c = 0; c < 3; c++) {
                    colorError += (actual[i + c] - expected[i + c]).abs();
                    colorCount++;
                  }
                }
              }
              expect(alphaError / (actual.length / 4), lessThan(3));
              expect(colorCount, greaterThan(0));
              expect(colorError / colorCount, lessThan(10));
            } finally {
              image.dispose();
            }
          }
          final output = File(
            multi
                ? 'artifacts/review/focus-selection/multi-export.mov'
                : 'artifacts/review/focus-segment-0.8.107/focus-export.mov',
          );
          await output.parent.create(recursive: true);
          await file.copy(output.path);
        } finally {
          await store.dispose();
          PathProviderPlatform.instance = previous;
          await dir.delete(recursive: true);
        }
      },
      skip: !const bool.fromEnvironment('NATIVE_EXPORT_TEST'),
      timeout: const Timeout(Duration(minutes: 2)),
    );
  }
}
