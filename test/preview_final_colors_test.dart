import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/export_timeline.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('hard cut preview shows final SVG fills like export without changing clock', () async {
    final store = ArtworkStore();
    try {
      final plan = await ProjectPlan.build(
        DoodleProject(
          settings: const ProjectSettings(
            hand: 4,
            videoWidth: 100,
            videoHeight: 100,
            transition: Transition.none,
          ),
          scenes: [
            for (final color in ['#ff0000', '#0000ff'])
              Scene(
                graphics: [
                  Graphic(
                    svg:
                        '<svg width="100" height="100"><path d="M0 0H100V100H0Z" fill="$color"/></svg>',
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
      final renderer = DoodleRenderer(store);
      final samples = exportSamples(plan);
      final finalSample = samples.lastWhere((s) => s.sceneIndex == 0);
      final before = await renderer.frame(plan, .5, scale: 1);
      final preview = await renderer.frame(plan, finalSample.time, scale: 1);
      final exported = await renderer.frame(
        plan,
        finalSample.time,
        exportSample: finalSample,
        scale: 1,
      );
      final next = await renderer.frame(plan, 1.5, scale: 1);
      try {
        Future<List<int>> center(Image im) async {
          final d = (await im.toByteData())!;
          final offset = (50 * im.width + 50) * 4;
          return [
            d.getUint8(offset),
            d.getUint8(offset + 1),
            d.getUint8(offset + 2),
          ];
        }

        expect(await center(before), [255, 255, 255]);
        expect(await center(preview), [255, 0, 0]);
        expect(
          (await preview.toByteData())!.buffer.asUint8List(),
          (await exported.toByteData())!.buffer.asUint8List(),
        );
        expect(await center(next), [255, 255, 255]);
        expect(plan.duration, 2);
        expect(plan.indexAt(1), 1);
        expect(samples.length, 75);
      } finally {
        before.dispose();
        preview.dispose();
        exported.dispose();
        next.dispose();
      }
    } finally {
      await store.dispose();
    }
  });
}
