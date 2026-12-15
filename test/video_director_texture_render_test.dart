import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/document/domain/image_element.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/video_director/domain/production/director_artwork_revision.dart';
import 'package:mbsketch/features/video_director/domain/director_reference.dart';
import 'package:mbsketch/core/media/export_service.dart';

import 'video_director_reference_test.dart'
    show ImageGenerator, RevisionVisualAi;

class _Paths extends PathProviderPlatform {
  _Paths(this.path);
  final String path;
  @override
  Future<String?> getTemporaryPath() async => path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('textured vector revision retains pixels, inherited entrance and exact preview/export frames', () async {
    final png = await File(
      'test/fixtures/video_director_texture/reference-document.png',
    ).readAsBytes();
    final art = ArtworkStore();
    final ai = RevisionVisualAi();
    final revision = DirectorArtworkRevision(
      ai,
      art,
      images: ImageGenerator(png),
    );
    const svg =
        '<svg width="560" height="420"><path d="M10 10 H550 V410 H10 Z" stroke="#222222" fill="none"/></svg>';
    final original = Graphic(
      svg: svg,
      x: 20,
      y: 20,
      width: 560,
      height: 420,
      duration: 1,
    );
    try {
      final next = await revision.revise(
        original,
        instruction: 'Match textured ink',
        model: 'test',
        effort: 'low',
        style: 'Whiteboard Classic',
        reference: DirectorReference(DirectorImageRole.style, 'texture', png),
      );
      expect(next.svg, svg);
      expect(next.rect, original.rect);
      expect((await art.load(next)).isRaster, true);
      expect(ImageElement.of(next)!.entrance, Entrance.handDrawn);
      final project = DoodleProject(
        settings: const ProjectSettings(
          showBrand: false,
          hand: 4,
          videoWidth: 640,
          videoHeight: 480,
        ),
        scenes: [
          Scene(graphics: [next]),
        ],
      );
      final plan = await ProjectPlan.build(project, art);
      final renderer = DoodleRenderer(art);
      final inkCounts = <int>[];
      for (final time in [.25, .5, 1.0]) {
        Future<List<int>> render(bool cached) async {
          final recorder = ui.PictureRecorder();
          renderer.paintScene(
            ui.Canvas(recorder),
            project.settings,
            plan.segments.single.plan,
            time,
            showHand: false,
            usePreviewCache: cached,
          );
          final picture = recorder.endRecording();
          final image = await picture.toImage(720, 540);
          try {
            return (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
                .buffer
                .asUint8List()
                .toList();
          } finally {
            image.dispose();
            picture.dispose();
          }
        }

        final preview = await render(true), export = await render(false);
        expect(preview, export, reason: 'Texture/reveal parity at $time');
        var count = 0;
        final colors = <int>{};
        for (var i = 0; i < export.length; i += 4) {
          if (export[i] < 245 || export[i + 1] < 245 || export[i + 2] < 245) {
            count++;
          }
          colors.add((export[i] << 16) | (export[i + 1] << 8) | export[i + 2]);
        }
        inkCounts.add(count);
        expect(
          colors.length,
          greaterThan(200),
          reason: 'Retain rich ink/shading, not a flat outline',
        );
      }
      expect(inkCounts[0], lessThan(inkCounts[1]));
      expect(inkCounts[1], lessThan(inkCounts[2]));
      final faded = await revision.revise(
        original,
        instruction: 'Match textured ink',
        model: 'test',
        effort: 'low',
        style: 'Whiteboard Classic',
        reference: DirectorReference(DirectorImageRole.style, 'texture', png),
        entrance: Entrance.fadeIn,
      );
      expect(ImageElement.of(faded)!.entrance, Entrance.fadeIn);
      if (const bool.fromEnvironment('NATIVE_EXPORT_TEST')) {
        final output = await Directory.systemTemp.createTemp(
          'director-texture-export-',
        );
        final previous = PathProviderPlatform.instance;
        PathProviderPlatform.instance = _Paths(output.path);
        try {
          final video = await ExportService().mp4(plan, renderer, (_) {});
          final file = File('${output.path}/video.mp4');
          await file.writeAsBytes(video);
          final info = await Process.run('ffprobe', [
            '-v',
            'error',
            '-select_streams',
            'v:0',
            '-show_entries',
            'stream=codec_name,width,height',
            '-of',
            'json',
            file.path,
          ]);
          expect(info.exitCode, 0);
          expect(info.stdout, contains('h264'));
          expect(info.stdout, contains('640'));
          expect(info.stdout, contains('480'));
          stdout.writeln('TEXTURE_NATIVE_EXPORT ${file.path}');
        } finally {
          PathProviderPlatform.instance = previous;
        }
      }
    } finally {
      await ai.close();
      art.dispose();
    }
  });
}
