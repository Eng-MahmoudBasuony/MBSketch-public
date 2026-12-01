import 'dart:ui' as ui;
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/artwork_placement.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';

Future<ui.Rect> redBounds(ui.Image image) async {
  final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  int left = image.width, top = image.height, right = -1, bottom = -1;
  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      final offset = (y * image.width + x) * 4;
      if (data.getUint8(offset) > 180 &&
          data.getUint8(offset + 1) < 80 &&
          data.getUint8(offset + 2) < 80) {
        if (x < left) left = x;
        if (x > right) right = x;
        if (y < top) top = y;
        if (y > bottom) bottom = y;
      }
    }
  }
  return ui.Rect.fromLTRB(
    left.toDouble(),
    top.toDouble(),
    right + 1.0,
    bottom + 1.0,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('contain placement keeps source aspect ratio and painted center', () {
    final placement = ArtworkPlacement.fit(
      const ui.Size(20, 100),
      const ui.Size(200, 100),
    );
    expect(placement.scale, 1);
    expect(placement.paintedSize, const ui.Size(20, 100));
    expect(placement.center, const ui.Offset(10, 50));
  });
  test(
    'settled renderer rotates artwork around its placement center',
    () async {
      final store = ArtworkStore();
      try {
        Future<ui.Rect> render(double rotation) async {
          final plan = await ProjectPlan.build(
            DoodleProject(
              settings: const ProjectSettings(hand: 4),
              scenes: [
                Scene(
                  graphics: [
                    Graphic(
                      svg: '<svg width="80" height="20"><rect width="80" height="20" fill="#ff0000"/></svg>',
                      x: 100,
                      y: 100,
                      width: 80,
                      height: 20,
                      rotation: rotation,
                      duration: 0,
                    ),
                  ],
                ),
              ],
            ),
            store,
          );
          final image = await DoodleRenderer(store).frame(plan, 0, scale: 1);
          try {
            return await redBounds(image);
          } finally {
            image.dispose();
          }
        }

        final original = await render(0), rotated = await render(math.pi / 2);
        expect(rotated.center.dx, closeTo(original.center.dx, 1));
        expect(rotated.center.dy, closeTo(original.center.dy, 1));
        expect(rotated.width, closeTo(original.height, 1));
        expect(rotated.height, closeTo(original.width, 1));
      } finally {
        await store.dispose();
      }
    },
  );
  for (final size in [const ui.Size(20, 100), const ui.Size(100, 20)]) {
    test('pop center stays fixed for $size in oversized bounds', () async {
      final store = ArtworkStore();
      try {
        final plan = await ProjectPlan.build(
          DoodleProject(
            settings: const ProjectSettings(hand: 4, entrance: Entrance.popIn),
            scenes: [
              Scene(
                graphics: [
                  Graphic(
                    svg:
                        '<svg width="${size.width}" height="${size.height}"><rect width="${size.width}" height="${size.height}" fill="#ff0000"/></svg>',
                    x: 150,
                    y: 150,
                    width: 200,
                    height: 200,
                    duration: 1,
                  ),
                ],
              ),
            ],
          ),
          store,
        );
        final renderer = DoodleRenderer(store);
        final early = await renderer.frame(plan, .2, scale: 1),
            settled = await renderer.frame(plan, 1, scale: 1);
        try {
          final a = await redBounds(early), b = await redBounds(settled);
          expect(a.isEmpty, false);
          expect(b.isEmpty, false);
          expect(a.center.dx, closeTo(b.center.dx, 1));
          expect(a.center.dy, closeTo(b.center.dy, 1));
          expect(a.width, lessThan(b.width));
          expect(a.height, lessThan(b.height));
        } finally {
          early.dispose();
          settled.dispose();
        }
      } finally {
        await store.dispose();
      }
    });
  }
}
