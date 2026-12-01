import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/media/export_service.dart';

import 'element_exit_test.dart' show square;
import 'image_elements_test.dart' show docsPng;

import 'package:mbsketch/features/image_elements/application/image_import.dart';

import 'dart:ui' as ui;

import 'package:mbsketch/core/document/domain/element_exit.dart';

class _Paths extends PathProviderPlatform {
  _Paths(this.path);
  final String path;
  @override
  Future<String?> getTemporaryPath() async => path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Saved exit strategies match intermediate preview and disappear in encoded video',
    () async {
      final temp = await Directory.systemTemp.createTemp(
        'mbsketch-image-export-',
      );
      final previous = PathProviderPlatform.instance;
      PathProviderPlatform.instance = _Paths(temp.path);
      final store = ArtworkStore();
      try {
        final imported = await ImageImport(store)
            .create('Raster exit', await docsPng(), const ui.Size(128, 72));
        final raster = ElementExitSettings.apply(
          imported.copyWith(
            x: 75,
            y: 42,
            width: 45,
            height: 25,
            duration: 0,
            sourceJson: freezeSource({
              ...imported.sourceJson,
              'FlutterIndependentTiming': true,
            }),
          ),
          const ElementExitSettings(hold: 1, duration: 1),
        );
        final project = DoodleProject(
          settings: const ProjectSettings(
            hand: 4,
            videoWidth: 128,
            videoHeight: 72,
            transition: Transition.none,
          ),
          scenes: [
            Scene(
              graphics: [
                raster,
                for (final motion in ExitMotion.values)
                  ElementExitSettings.apply(
                    square(motion.name).copyWith(
                      x: 5 + motion.index * 40,
                      y: 10,
                      width: 30,
                      height: 30,
                      sourceJson: freezeSource({
                        'FlutterIndependentTiming': true,
                      }),
                    ),
                    ElementExitSettings(hold: 1, duration: 1, motion: motion),
                  ),
              ],
              holdDuration: 4,
            ),
          ],
        );
        final file = File('${temp.path}/portable.mbsketch');
        await file.writeAsString(jsonEncode(project.toJson()));
        final reopened = DoodleProject.decode(await file.readAsString());
        final plan = await ProjectPlan.build(reopened, store);
        final renderer = DoodleRenderer(store);
        final video = await ExportService().mp4(plan, renderer, (_) {});
        final output = File('${temp.path}/docs.mp4');
        await output.writeAsBytes(video);
        for (final time in [1.5, 2.1, 2.5, 2.9, 3.2, 4.0]) {
          final decoded = await Process.run('ffmpeg', [
            '-v',
            'error',
            '-ss',
            time.toString(),
            '-i',
            output.path,
            '-frames:v',
            '1',
            '-f',
            'rawvideo',
            '-pix_fmt',
            'rgba',
            'pipe:1',
          ], stdoutEncoding: null);
          expect(decoded.exitCode, 0, reason: decoded.stderr.toString());
          final expected = await renderer.frame(plan, time, hideHand: true);
          final pixels = (await expected.toByteData())!.buffer.asUint8List();
          final actual = decoded.stdout as List<int>;
          expect(actual.length, pixels.length);
          var difference = 0;
          for (var i = 0; i < pixels.length; i++) {
            difference += (actual[i] - pixels[i]).abs();
          }
          expect(
            difference / pixels.length,
            lessThan(12),
            reason: 'Encoded exits should agree with preview within codec tolerance',
          );
          expected.dispose();
        }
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
