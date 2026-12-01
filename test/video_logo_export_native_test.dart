import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/media/export_service.dart';

class _Paths extends PathProviderPlatform {
  _Paths(this.path);
  final String path;
  @override
  Future<String?> getTemporaryPath() async => path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final width in [1920, 3840]) {
    test(
      'legacy logo is absent from decoded MOV and MP4 at width $width',
      () async {
        final temp = await Directory.systemTemp.createTemp(
          'mbsketch-no-video-logo-',
        );
        final previous = PathProviderPlatform.instance;
        PathProviderPlatform.instance = _Paths(temp.path);
        final store = ArtworkStore();
        try {
          final plan = await ProjectPlan.build(
            DoodleProject(
              settings: ProjectSettings(
                showBrand: true,
                boardBackground: BoardBackground.transparent,
                hand: 4,
                videoWidth: width,
                videoHeight: width * 9 ~/ 16,
              ),
              scenes: [
                Scene(
                  graphics: [
                    Graphic(svg: '<svg width="1" height="1"/>', duration: .1),
                  ],
                ),
              ],
            ),
            store,
          );
          final renderer = DoodleRenderer(store);
          for (final mov in [true, false]) {
            final exportPlan = mov
                ? plan
                : await ProjectPlan.build(
                    plan.project.copyWith(
                      settings: plan.project.settings.copyWith(
                        boardBackground: BoardBackground.solid,
                        backgroundColor: 0xff000000,
                      ),
                    ),
                    store,
                  );
            final artifact = await ExportService().artifact(
              exportPlan,
              renderer,
              (_) {},
              format: mov ? 'mov' : 'mp4',
            );
            expect(artifact.bytes, isNull);
            final file = File(artifact.filePath!);
            try {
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
              expect(frame.length, width * (width * 9 ~/ 16) * 4);
              // Transparent MOV stays empty; opaque MP4 stays uniformly black.
              // Any personal mark adds visible pixels somewhere in this frame.
              for (var i = 0; i < frame.length; i += 4) {
                if (mov) {
                  if (frame[i + 3] != 0) {
                    fail('Unexpected visible MOV pixel ${i ~/ 4}');
                  }
                } else {
                  if (frame[i] > 3 || frame[i + 1] > 3 || frame[i + 2] > 3) {
                    fail('Unexpected non-black MP4 pixel ${i ~/ 4}');
                  }
                }
              }
            } finally {
              await artifact.dispose();
              expect(await file.exists(), isFalse);
            }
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
}
