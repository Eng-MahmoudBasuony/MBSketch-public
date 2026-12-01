import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/document/domain/project.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'relative nested viewport matches explicit geometry, clips and lengths',
    () {
      final clips = <ui.Path?>[];
      final result = SvgContours.parse(
        '<svg width="200" height="100"><svg x="25%" y="10%" width="50%" height="80%" viewBox="0 0 100 80"><path d="M-20 40H150"/></svg></svg>',
        onStrokeClips: clips.addAll,
      );
      expect(
        clips.single!.getBounds(),
        const ui.Rect.fromLTWH(50, 10, 100, 80),
      );
      expect(
        result.$1.single.getBounds(),
        const ui.Rect.fromLTRB(30, 50, 200, 50),
      );
      expect(result.$1.single.computeMetrics().single.length, 170);
      expect(
        result.$2.where(
          (w) => w.startsWith('Relative') || w.startsWith('Percentage'),
        ),
        isEmpty,
      );
    },
  );
  test('omitted dimensions fill parent and px dimensions are accepted', () {
    final clips = <ui.Path?>[];
    SvgContours.parse(
      '<svg width="200px" height="100px"><svg><path d="M0 20H300"/></svg></svg>',
      onStrokeClips: clips.addAll,
    );
    expect(clips.single!.getBounds(), const ui.Rect.fromLTWH(0, 0, 200, 100));
  });
  test('viewBox letterboxing resolves percentages in viewport user units', () {
    final clips = <ui.Path?>[];
    SvgContours.parse(
      '<svg width="200" height="200" viewBox="0 0 100 50"><svg width="50%" height="50%"><path d="M0 10H200"/></svg></svg>',
      onStrokeClips: clips.addAll,
    );
    expect(clips.single!.getBounds(), const ui.Rect.fromLTWH(0, 50, 100, 100));
  });
  test(
    'symbol use resolves percentages and zero dimensions suppress geometry',
    () {
      final clips = <ui.Path?>[];
      final result = SvgContours.parse(
        '<svg width="200" height="100"><defs><symbol id="s" viewBox="0 0 10 10"><path d="M0 5H20"/></symbol></defs><use href="#s" x="50%" width="25%" height="50%"/><svg width="0%"><path d="M0 0H10"/></svg></svg>',
        onStrokeClips: clips.addAll,
      );
      expect(result.$1, hasLength(1));
      expect(clips.single!.getBounds(), const ui.Rect.fromLTWH(100, 0, 50, 50));
    },
  );
  test('relative and explicit viewports produce identical animated pixels', () async {
    final store = ArtworkStore();
    try {
      Future<List<int>> pixels(String dimensions) async {
        final graphic = Graphic(
          svg:
              '<svg width="200" height="100"><svg $dimensions><path d="M-20 40H150" stroke="black" fill="none"/></svg></svg>',
          width: 200,
          height: 100,
          duration: 1,
        );
        final plan = await ProjectPlan.build(
          DoodleProject(
            settings: const ProjectSettings(hand: 4),
            scenes: [
              Scene(graphics: [graphic]),
            ],
          ),
          store,
        );
        final image = await DoodleRenderer(store).frame(plan, .7, scale: 1);
        try {
          return (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
              .buffer
              .asUint8List();
        } finally {
          image.dispose();
        }
      }

      final relative = await pixels('x="25%" y="10%" width="50%" height="80%"');
      final explicit = await pixels('x="50" y="10" width="100" height="80"');
      expect(relative, explicit);
      var inkPixels = 0;
      for (var i = 0; i < relative.length; i += 4) {
        if (relative[i] < 64 &&
            relative[i + 1] < 64 &&
            relative[i + 2] < 64 &&
            relative[i + 3] > 200) {
          inkPixels++;
        }
      }
      expect(inkPixels, greaterThan(20));
    } finally {
      await store.dispose();
    }
  });
}
