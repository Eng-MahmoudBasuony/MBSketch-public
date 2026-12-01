import 'dart:ui';

import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/stroke_reveal.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'animated export frame contains repeated thin-pen runs and gaps',
    () async {
      final store = ArtworkStore();
      try {
        final plan = await ProjectPlan.build(
          DoodleProject(
            settings: const ProjectSettings(hand: 4, strokeWidth: .25),
            scenes: [
              Scene(
                graphics: [
                  Graphic(
                    svg: '<svg width="100" height="100"><path d="M0 50H100" stroke="black"/></svg>',
                    width: 100,
                    height: 100,
                    duration: 1,
                  ),
                ],
              ),
            ],
          ),
          store,
        );
        final image = await DoodleRenderer(store).frame(plan, .5, scale: 2);
        try {
          final data = (await image.toByteData(
            format: ImageByteFormat.rawRgba,
          ))!;
          int red(int x) => data.getUint8((100 * image.width + x * 2) * 4);
          expect(red(50), lessThan(250));
          expect(red(25), 255);
          expect(red(75), 255);
        } finally {
          image.dispose();
        }
      } finally {
        await store.dispose();
      }
    },
  );

  test(
    'whole closed contour retains its closing join, partial dash stays open',
    () {
      final metric = (Path()..addRect(const Rect.fromLTWH(0, 0, 40, 30)))
          .computeMetrics()
          .single;
      final complete = revealStroke(
        metric,
        metric.length,
        2,
        1,
      ).computeMetrics().single;
      expect(complete.isClosed, isTrue);
      expect(complete.length, closeTo(metric.length, 1e-6));
      final partial = revealStroke(
        metric,
        metric.length,
        2,
        .1,
      ).computeMetrics().single;
      expect(partial.isClosed, isFalse);
      expect(partial.length, closeTo(metric.length * .2, 1e-6));
      final thin = revealStroke(
        metric,
        metric.length,
        .25,
        .5,
      ).computeMetrics();
      expect(thin.every((run) => !run.isClosed), isTrue);
    },
  );

  test('completed contour pixels match the original closed stroke', () async {
    final original = Path()..addRect(const Rect.fromLTWH(15, 15, 40, 30));
    final metric = original.computeMetrics().single;
    final revealed = revealStroke(metric, metric.length, 2, 1);
    final pixels = <List<int>>[];
    for (final path in [original, revealed]) {
      final recorder = PictureRecorder();
      Canvas(recorder).drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8
          ..strokeJoin = StrokeJoin.miter
          ..strokeMiterLimit = 10,
      );
      final picture = recorder.endRecording();
      final image = await picture.toImage(80, 70);
      pixels.add((await image.toByteData())!.buffer.asUint8List());
      image.dispose();
      picture.dispose();
    }
    expect(pixels[1], pixels[0]);
  });

  final line =
      (Path()
            ..moveTo(0, 0)
            ..lineTo(100, 0))
          .computeMetrics()
          .single;
  test('default width preserves existing contiguous reveal', () {
    final path = revealStroke(line, 100, 2, .25);
    expect(path.computeMetrics().single.length, 50);
  });
  test('thin pen repeats dash and gap, matching WPF pattern units', () {
    final path = revealStroke(line, 100, .25, .5);
    final runs = path.computeMetrics().toList();
    expect(runs.map((m) => m.length), [12.5, 25, 12.5]);
    expect(runs.map((m) => m.getTangentForOffset(0)!.position.dx), [
      0,
      37.5,
      87.5,
    ]);
  });
  test(
    'closed contour tail uses full geometry, separate from timing length',
    () {
      final closed =
          (Path()
                ..moveTo(0, 0)
                ..lineTo(100, 0)
                ..lineTo(100, 100)
                ..close())
              .computeMetrics()
              .single;
      final revealed = revealStroke(closed, 200, .5, .5);
      expect(revealed.computeMetrics().map((m) => m.length), [50, 100]);
      expect(closed.length, greaterThan(300));
    },
  );
}
