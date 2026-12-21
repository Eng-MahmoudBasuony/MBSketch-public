import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/grip_footprint.dart';
import 'package:mbsketch/core/rendering/grip_track.dart';
import 'package:mbsketch/core/rendering/hand_contact.dart';
import 'package:mbsketch/core/rendering/letter_strokes.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Arabic dot approaches cover less ink at the same nib coordinates',
    () async {
      final store = ArtworkStore();
      addTearDown(store.dispose);
      await store.loadHands();
      const settings = ProjectSettings(hand: 2);
      final title = Graphic(
        text: 'تردد الصوت',
        x: 100,
        y: 60,
        width: 340,
        height: 70,
        duration: 2,
        font: 'Noto Sans Arabic',
        fontSize: 48,
        sourceJson: const {writingKey: automaticGuide},
      );
      final plan = await ScenePlan.build(
        Scene(graphics: [title]),
        settings,
        store,
      );
      final track = GripTrack.forScene(
        plan,
        settings.size,
        gripShape(store, settings)!,
      );
      final layer = plan.graphics.single;
      final renderer = DoodleRenderer(store);
      var original = 0, adjusted = 0;
      for (var i = 1; i < 60; i++) {
        final t = i / 30;
        if (!layer.motion!.nearTap(layer.progress(t))) continue;
        final recorder = PictureRecorder();
        final canvas = Canvas(recorder)..translate(-title.x, -title.y);
        final pose = renderer.paintInk(
          canvas,
          settings,
          [layer],
          t,
          showHand: false,
        )!;
        for (final writing in [false, true]) {
          canvas.translate(title.width, 0);
          paintContactHand(canvas, title.rect, track, 1, t, pose, (
            target,
            hand,
          ) {
            expect(hand.point, pose.point);
            expect(hand.writing, isTrue);
            renderer.paintHand(target, settings, writing ? hand : pose);
          }, croppedWrist: true);
        }
        final counts = await _overlap(
          recorder.endRecording(),
          title.width.toInt(),
          title.height.toInt(),
        );
        original += counts.$1;
        adjusted += counts.$2;
      }
      expect(original, greaterThan(0));
      expect(adjusted, lessThan(original));
    },
  );
}

/// The three panels share the same timestamp and crop. Count overlap of
/// actual alpha masks so antialiasing and background color do not bias it.
Future<(int, int)> _overlap(Picture picture, int width, int height) async {
  Image? image;
  try {
    image = await picture.toImage(width * 3, height);
    final pixels = (await image.toByteData())!;
    var original = 0, adjusted = 0;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final alpha = 4 * (y * 3 * width + x) + 3;
        if (pixels.getUint8(alpha) < 128) continue;
        if (pixels.getUint8(alpha + 4 * width) >= 128) original++;
        if (pixels.getUint8(alpha + 8 * width) >= 128) adjusted++;
      }
    }
    return (original, adjusted);
  } finally {
    image?.dispose();
    picture.dispose();
  }
}
