import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/custom_hand_placement.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/wrist_motion.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('opposite strokes reverse the wrist and preserve neutral endpoints', () {
    final right = WristMotion.sample(1, (t) => Offset(t, 0));
    final left = WristMotion.sample(1, (t) => Offset(-t, 0));
    expect(right.at(.5).angle, isNegative);
    expect(left.at(.5).angle, -right.at(.5).angle);
    expect(left.at(.5).tilt, -right.at(.5).tilt);
    expect(right.at(0), restingWrist);
    expect(left.at(1), restingWrist);
    expect(WristMotion.sample(.1, (_) => Offset.zero).at(.05), restingWrist);
  });

  test('sharp reversals stay bounded and seeking is deterministic', () {
    final track = WristMotion.sample(1, (t) => Offset(0, (t - .5).abs()));
    final early = track.at(.25);
    expect(early.angle, isNegative);
    expect(track.at(.75).angle, isPositive);
    expect(track.at(.5).angle, closeTo(0, 1e-8));
    for (var i = 1; i <= 24; i++) {
      final pose = track.at(i / 24);
      expect(pose.angle.abs(), lessThan(.19));
      expect(pose.tilt.abs(), lessThan(.045));
      expect((pose.angle - track.at((i - 1) / 24).angle).abs(), lessThan(.09));
    }
    expect(track.at(.25), early);
  });

  test('rotation and tilt keep a calibrated nib fixed after zoom', () async {
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final source = PictureRecorder();
    Canvas(source).drawCircle(const Offset(20, 30), 3, Paint());
    final marker = source.endRecording();
    store.customHands['marker'] = await marker.toImage(80, 80);
    marker.dispose();
    final settings = ProjectSettings(
      hand: 5,
      customHand: 'marker',
      customHandPlacement: CustomHandPlacement(tipX: .25, tipY: .375, scale: 1),
    );
    for (final angle in [-.18, .18]) {
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder)..scale(2);
      final original = canvas.getTransform();
      DoodleRenderer(store).paintHand(
        canvas,
        settings,
        InkHandPose(const Offset(50, 50), .8, (angle: angle, tilt: .04)),
      );
      expect(canvas.getTransform(), orderedEquals(original));
      final picture = recorder.endRecording();
      final image = await picture.toImage(200, 200);
      final data = (await image.toByteData())!;
      image.dispose();
      picture.dispose();
      double x = 0, y = 0, total = 0;
      for (var i = 0; i < 40000; i++) {
        final alpha = data.getUint8(4 * i + 3);
        x += (i % 200 + .5) * alpha;
        y += (i ~/ 200 + .5) * alpha;
        total += alpha;
      }
      expect(x / total, closeTo(100, .2));
      expect(y / total, closeTo(100, .2));
    }
  });
}
