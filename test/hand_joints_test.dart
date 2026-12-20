import 'support/hand_mesh.dart';

import 'dart:math' as math;
import 'dart:ui' show Size;

import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/document/domain/drawing_hands.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/hand_rig.dart';
import 'package:mbsketch/core/rendering/wrist_motion.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final store = ArtworkStore();
  setUpAll(store.loadHands);
  tearDownAll(store.dispose);
  test('no rig for custom, missing or mismatched images', () {
    for (final id in [-1, 4, 5, 99, 0, 14]) {
      expect(HandRig.resolve(id, const Size(1536, 1024)), isNull);
    }
  });
  Offset line(double t) => Offset(40 * t, 12 * t);

  test('legacy motion stays rigid and lift releases only the fingers', () {
    final legacy = WristMotion.sample(1, line);
    final grip = WristMotion.sample(1, line, articulated: true);
    final lift = WristMotion.sample(
      1,
      line,
      articulated: true,
      liftSeconds: .2,
    );
    expect(legacy.jointsAt(.9), isNull);
    expect(lift.at(.9), legacy.at(.9));
    expect(lift.jointsAt(.5), grip.jointsAt(.5));
    final a = lift.jointsAt(.9)!, b = grip.jointsAt(.9)!;
    expect(a.index, greaterThan(b.index));
    expect(a.thumb, lessThan(b.thumb));
    expect(a.wrist, b.wrist);
    expect(lift.jointsAt(0), lift.jointsAt(1));
    expect(lift.jointsAt(.9), a);
  });

  for (final id in [
    ...legacyHandAssets.indexed.map((e) => e.$1),
    for (int i = 0; i < additionalHands.length; i++) 6 + i,
  ]) {
    group('hand $id', () {
      late HandRig rig;
      setUp(() {
        final image = store.hands[id]!;
        final size = Size(image.width.toDouble(), image.height.toDouble());
        rig = HandRig.resolve(id, size)!;
        expect(HandRig.resolve(id, size), same(rig));
      });
      test('every calibrated joint moves independently of the barrel', () {
        final base = rig.coordinates;
        for (final joint in [
          (index: .1, thumb: 0.0, middle: 0.0, wrist: 0.0),
          (index: 0.0, thumb: .1, middle: 0.0, wrist: 0.0),
          (index: 0.0, thumb: 0.0, middle: .1, wrist: 0.0),
          (index: 0.0, thumb: 0.0, middle: 0.0, wrist: .1),
        ]) {
          final moved = rig.positions(joint);
          var peak = 0.0;
          for (var i = 0; i < base.length; i += 2) {
            final point = Offset(base[i], base[i + 1]);
            final delta = (point - Offset(moved[i], moved[i + 1])).distance;
            final axis = rig.profile.cap - rig.tip;
            final local = point - rig.tip;
            final projection =
                ((local.dx * axis.dx + local.dy * axis.dy) /
                        axis.distanceSquared)
                    .clamp(0.0, 1.0);
            if ((local - axis * projection).distance <
                rig.profile.clearance - 2) {
              expect(delta, 0);
            }
            if (id == 14) {
              final shaft = ((point.dx - 10) * .84 - (point.dy - 6) * .54)
                  .abs();
              if (shaft < 65 && point.dy < 720) expect(delta, 0);
              if (point.dy > 900 && joint.wrist == 0) expect(delta, 0);
              if (point.dy < 500 && joint.wrist != 0) expect(delta, 0);
            }
            peak = math.max(peak, delta);
          }
          expect(peak, greaterThan(5));
        }
      });

      test('extreme grip combinations never fold the textured triangles', () {
        final smallest = minimumGripArea(rig);
        expect(smallest, greaterThan(50));
      });
    });
  }
}
