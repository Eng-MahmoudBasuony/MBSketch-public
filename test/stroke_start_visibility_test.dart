
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'thin pen hides delayed graphics and future contours until their turn',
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
                    svg: '<svg width="100" height="100"><path d="M0 20H100 M0 80H100" stroke="black"/></svg>',
                    width: 100,
                    height: 100,
                    delay: 1,
                    duration: 2,
                  ),
                ],
              ),
            ],
          ),
          store,
        );
        final renderer = DoodleRenderer(store);
        Future<int> ink(double time, int row) async {
          final image = await renderer.frame(plan, time, scale: 2);
          try {
            final data = (await image.toByteData())!;
            var count = 0;
            for (var y = row * 2 - 1; y <= row * 2 + 1; y++) {
              for (var x = 0; x < 200; x++) {
                if (data.getUint8((y * image.width + x) * 4) < 250) count++;
              }
            }
            return count;
          } finally {
            image.dispose();
          }
        }

        for (final time in [0.0, .5, 1.0]) {
          expect(await ink(time, 20), 0, reason: 'first stroke at $time');
          expect(await ink(time, 80), 0, reason: 'future stroke at $time');
        }
        expect(await ink(1.5, 20), greaterThan(0));
        expect(await ink(1.5, 80), 0);
        expect(await ink(2.5, 80), greaterThan(0));
      } finally {
        await store.dispose();
      }
    },
  );
}
