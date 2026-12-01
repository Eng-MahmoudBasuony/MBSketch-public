import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:mbsketch/core/document/domain/image_element.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/document/domain/raster_artwork.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/features/image_elements/application/image_import.dart';
import 'package:mbsketch/core/media/export_service.dart';

import 'image_elements_test.dart' show docsPng, underline;

class _Paths extends PathProviderPlatform {
  _Paths(this.path);
  final String path;
  @override
  Future<String?> getTemporaryPath() async => path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Saved cropped Docs image fades then delayed underline in encoded video',
    () async {
      final temp = await Directory.systemTemp.createTemp(
        'mbsketch-image-export-',
      );
      final previous = PathProviderPlatform.instance;
      PathProviderPlatform.instance = _Paths(temp.path);
      final store = ArtworkStore();
      try {
        final imported = await ImageImport(store)
            .create('Docs', await docsPng(), const ui.Size(960, 540));
        final image = imported.copyWith(
          x: 0,
          y: 0,
          width: 900,
          height: 450,
          duration: 1,
          sourceJson: freezeSource({
            ...imported.sourceJson,
            rasterArtworkKey: {
              ...rasterArtwork(imported)!,
              'crop': [.05, .1, .9, .8],
            },
            imageElementKey: const ImageElement(
              fadeIn: true,
              fadeDuration: .2,
            ).toJson(),
          }),
        );
        final line = underline().copyWith(
          x: 100,
          y: 250,
          width: 600,
          height: 20,
          delay: 5,
          duration: 3,
          sourceJson: freezeSource({'FlutterIndependentTiming': true}),
        );
        final project = DoodleProject(
          settings: const ProjectSettings(
            hand: 4,
            videoWidth: 128,
            videoHeight: 72,
            transition: Transition.none,
          ),
          scenes: [
            Scene(graphics: [image, line]),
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
        for (final time in [.1, .4, .7, 5.5, 6.5, 8.8]) {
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
            reason: 'Encoded image/underline should agree with preview within codec tolerance',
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
