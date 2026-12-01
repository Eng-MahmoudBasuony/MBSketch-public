import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/export_timeline.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';

Graphic shape(String color, double duration) => Graphic(
  svg:
      '<svg width="100" height="100"><path d="M0 0H100V100H0Z" fill="$color"/></svg>',
  width: 100,
  height: 100,
  duration: duration,
);
void main() {
  test(
    'final scene sample and hold contain the completed last stroke',
    () async {
      final store = ArtworkStore();
      try {
        final project = DoodleProject(
          settings: const ProjectSettings(hand: 4, strokeWidth: 2),
          scenes: [
            Scene(
              graphics: [
                Graphic(
                  svg: '<svg width="100" height="100"><path d="M0 20H100 M0 80H100" stroke="black" fill="none"/><path d="M20 40H80V70H20Z" fill="black"/></svg>',
                  width: 100,
                  height: 100,
                  duration: 2,
                ),
              ],
            ),
          ],
        );
        final plan = await ProjectPlan.build(project, store);
        final samples = exportSamples(plan);
        final lastAnimated = samples[samples.length - 16];
        final hold = samples.last;
        expect(lastAnimated.sceneTime, plan.segments.single.plan.duration);
        expect(hold.sceneTime, plan.segments.single.plan.duration);

        final renderer = DoodleRenderer(store);
        final before = await renderer.frame(
          plan,
          59 / 30,
          scale: 1,
          exportSample: const ExportSample(
            59 / 30,
            sceneIndex: 0,
            sceneTime: 59 / 30,
          ),
        );
        final completed = await renderer.frame(
          plan,
          hold.time,
          scale: 1,
          exportSample: hold,
        );
        try {
          Future<int> redAt(ui.Image image, int x, int y) async {
            final data = (await image.toByteData())!;
            return data.getUint8((y * image.width + x) * 4);
          }

          expect(await redAt(before, 50, 55), greaterThan(240));
          expect(await redAt(completed, 50, 55), lessThan(20));
        } finally {
          before.dispose();
          completed.dispose();
        }
      } finally {
        await store.dispose();
      }
    },
  );

  for (final transition in [Transition.wipe, Transition.crossfade]) {
    test(
      'preview and export overlay share camera transform for $transition',
      () async {
        final store = ArtworkStore();
        try {
          final plan = await ProjectPlan.build(
            DoodleProject(
              settings: ProjectSettings(
                hand: 4,
                transition: transition,
                transitionDuration: 1,
                entrance: Entrance.fadeIn,
              ),
              scenes: [
                Scene(
                  graphics: [shape('#ff0000', .5)],
                  cameras: [CameraMove(end: 1, toX: 450)],
                ),
                Scene(graphics: [shape('#0000ff', 1)]),
              ],
            ),
            store,
          );
          final renderer = DoodleRenderer(store);
          final preview = await renderer.frame(plan, 1.5, scale: .25);
          final exported = await renderer.frame(
            plan,
            1.5,
            scale: .25,
            exportSample: const ExportSample(
              1.5,
              sceneIndex: 0,
              sceneTime: 1,
              hideHand: true,
              transitionSegmentIndex: 1,
              transitionProgress: .5,
            ),
          );
          try {
            expect(
              (await preview.toByteData())!.buffer.asUint8List(),
              (await exported.toByteData())!.buffer.asUint8List(),
            );
          } finally {
            preview.dispose();
            exported.dispose();
          }
        } finally {
          await store.dispose();
        }
      },
    );
  }

  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'first transition frame exactly preserves the previous captured frame',
    () async {
      final art = ArtworkStore();
      try {
        final plan = await ProjectPlan.build(
          DoodleProject(
            settings: const ProjectSettings(
              hand: 4,
              transition: Transition.crossfade,
              entrance: Entrance.fadeIn,
            ),
            scenes: [
              Scene(
                graphics: [shape('#ff0000', 1)],
                cameras: [CameraMove(end: 1, toX: 450)],
              ),
              Scene(graphics: [shape('#0000ff', 1)]),
            ],
          ),
          art,
        );
        final samples = exportSamples(plan), renderer = DoodleRenderer(art);
        final before = samples[29], transition = samples[30];
        expect(transition.sceneTime, before.sceneTime);
        expect(transition.sceneIndex, 0);
        expect(transition.transitionProgress, 0);
        final a = await renderer.frame(
          plan,
          before.time,
          scale: 1,
          exportSample: before,
        );
        final b = await renderer.frame(
          plan,
          transition.time,
          scale: 1,
          exportSample: transition,
        );
        try {
          expect(
            (await a.toByteData())!.buffer.asUint8List(),
            (await b.toByteData())!.buffer.asUint8List(),
          );
        } finally {
          a.dispose();
          b.dispose();
        }
      } finally {
        await art.dispose();
      }
    },
  );
  test(
    'zero-duration scenes keep separate frames even at the same project time',
    () async {
      final art = ArtworkStore();
      try {
        final plan = await ProjectPlan.build(
          DoodleProject(
            settings: const ProjectSettings(hand: 4),
            scenes: [
              Scene(graphics: [shape('#ff0000', 0)]),
              Scene(graphics: [shape('#0000ff', 0)]),
            ],
          ),
          art,
        );
        final samples = exportSamples(plan);
        expect(samples[0].time, samples[1].time);
        expect(samples[0].sceneIndex, 0);
        expect(samples[1].sceneIndex, 1);
        final renderer = DoodleRenderer(art);
        for (var i = 0; i < 2; i++) {
          final frame = await renderer.frame(
            plan,
            samples[i].time,
            scale: 1,
            exportSample: samples[i],
          );
          final bytes = (await frame.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          final offset = (50 * frame.width + 50) * 4;
          expect(bytes.getUint8(offset), i == 0 ? 255 : 0);
          expect(bytes.getUint8(offset + 2), i == 0 ? 0 : 255);
          frame.dispose();
        }
        expect(samples.last.sceneIndex, 1);
        expect(samples.last.hideHand, isTrue);
      } finally {
        await art.dispose();
      }
    },
  );
}
