import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/export_timeline.dart';
import 'package:mbsketch/core/media/export_service.dart';

class TrackingRenderer extends DoodleRenderer {
  TrackingRenderer(super.store, {this.failAt});
  final int? failAt;
  final images = <ui.Image>[];
  @override
  Future<ui.Image> frame(
    ProjectPlan plan,
    double t, {
    double? scale,
    bool hideHand = false,
    ExportSample? exportSample,
  }) async {
    if (images.length == failAt) throw StateError('QA rendering failure');
    final image = await super.frame(
      plan,
      t,
      scale: scale,
      hideHand: hideHand,
      exportSample: exportSample,
    );
    images.add(image);
    return image;
  }
}

Future<ProjectPlan> fixture(ArtworkStore art) => ProjectPlan.build(
  DoodleProject(
    settings: const ProjectSettings(
      videoWidth: 640,
      videoHeight: 360,
      hand: 4,
      boardBackground: BoardBackground.transparent,
    ),
    scenes: [
      Scene(
        graphics: [
          Graphic(
            svg: '<svg width="100" height="100"><rect width="100" height="100" fill="red" fill-opacity=".5"/></svg>',
            width: 100,
            height: 100,
            x: 200,
            y: 200,
            duration: .2,
          ),
          Graphic(
            text: 'PNG عربي 123',
            x: 50,
            y: 50,
            width: 400,
            height: 70,
            duration: .2,
          ),
        ],
      ),
    ],
  ),
  art,
);
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'PNG ZIP preserves order, alpha, sampled shared frames and final hold',
    () async {
      final art = ArtworkStore();
      try {
        final plan = await fixture(art);
        final renderer = TrackingRenderer(art);
        final bytes = await ExportService().pngSequence(plan, renderer, (_) {});
        expect(renderer.images.every((image) => image.debugDisposed), isTrue);
        final zip = ZipDecoder().decodeBytes(bytes, verify: true);
        final samples = exportSamples(plan);
        expect(zip.length, samples.length);
        for (var i = 0; i < zip.length; i++) {
          expect(zip[i].name, 'frame_${i.toString().padLeft(6, '0')}.png');
        }
        for (final i in {0, zip.length ~/ 2, zip.length - 1}) {
          final codec = await ui.instantiateImageCodec(zip[i].content);
          final actual = (await codec.getNextFrame()).image;
          final sample = samples[i];
          final expected = await DoodleRenderer(art).frame(
            plan,
            sample.time,
            hideHand: sample.hideHand,
            exportSample: sample,
          );
          try {
            expect(actual.width, 640);
            expect(actual.height, 360);
            final rgba = (await actual.toByteData())!.buffer.asUint8List();
            expect(rgba, (await expected.toByteData())!.buffer.asUint8List());
            expect(rgba[3], 0);
            if (i == zip.length - 1) {
              expect(
                [for (var j = 3; j < rgba.length; j += 4) rgba[j]]
                    .any((a) => a > 0 && a < 255),
                isTrue,
              );
            }
          } finally {
            actual.dispose();
            expected.dispose();
            codec.dispose();
          }
        }
        for (final frame in zip.skip(zip.length - 15)) {
          expect(frame.content, zip.last.content);
        }
      } finally {
        await art.dispose();
      }
    },
  );
  test('PNG cancel and late render failure dispose delivered images; a fresh retry succeeds', () async {
    for (final failure in [false, true]) {
      final art = ArtworkStore();
      try {
        final plan = await fixture(art);
        final renderer = TrackingRenderer(art, failAt: failure ? 3 : null);
        final service = ExportService();
        var delivered = 0;
        await expectLater(
          service.pngSequence(plan, renderer, (_) {
            if (++delivered == 3 && !failure) service.cancelled = true;
          }),
          throwsA(failure ? isA<StateError>() : isA<ExportCancelled>()),
        );
        expect(delivered, 3);
        expect(renderer.images.length, 3);
        expect(renderer.images.every((image) => image.debugDisposed), isTrue);
        final retry = await ExportService().pngSequence(
          plan,
          DoodleRenderer(art),
          (_) {},
        );
        expect(
          ZipDecoder().decodeBytes(retry, verify: true).length,
          exportFrameCount(plan),
        );
      } finally {
        await art.dispose();
      }
    }
  });
  test(
    'PNG cancellation on final progress currently returns completed output',
    () async {
      final art = ArtworkStore();
      try {
        final plan = await fixture(art);
        final service = ExportService();
        final renderer = TrackingRenderer(art);
        final bytes = await service.pngSequence(plan, renderer, (progress) {
          if (progress == 1) service.cancelled = true;
        });
        expect(service.cancelled, isTrue);
        expect(
          ZipDecoder().decodeBytes(bytes, verify: true).length,
          exportFrameCount(plan),
        );
        expect(renderer.images.every((image) => image.debugDisposed), isTrue);
      } finally {
        await art.dispose();
      }
    },
  );
}
