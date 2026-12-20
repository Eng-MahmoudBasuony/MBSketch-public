import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/grip_occupancy.dart';
import 'package:mbsketch/core/rendering/grip_track.dart';
import 'package:mbsketch/core/rendering/hand_silhouette.dart';
import 'package:mbsketch/core/rendering/wrist_motion.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const board = Size(320, 180);
  const tip = Offset(50, 50);
  const shape = (
    palm: Offset(4, 5),
    wrist: Offset(8, 10),
    radius: 8.0,
    arm: Offset(0, 1),
  );
  final hand = HandSilhouette(shape, const [Offset(10, 0), Offset(30, 0)]);
  late GripOccupancy grid;
  setUp(() => grid = GripOccupancy(board));
  double risk({
    double angle = 0,
    WristPose wrist = restingWrist,
    Rect? camera,
  }) => grid.cost(hand, tip, 1, angle, wrist, camera ?? (Offset.zero & board));

  test('identical landmarks distinguish solid material from a gap', () {
    grid.rebuild([const Rect.fromLTWH(69, 49, 3, 3)]);
    expect(risk(), 0);
    final filled = HandSilhouette(shape, const [Offset(20, 0)]);
    expect(grid.cost(filled, tip, 1, 0, restingWrist, Offset.zero & board), 1);
  });

  test('rotation, tilt, viewport and ink changes affect coverage', () {
    grid.rebuild([const Rect.fromLTWH(59, 49, 3, 3)]);
    expect(risk(), .5);
    expect(risk(angle: pi / 2), 0);
    expect(risk(angle: pi / 2, wrist: (angle: -pi / 2, tilt: 0.0)), .5);
    expect(risk(wrist: (angle: 0.0, tilt: .3)), 0);
    expect(risk(camera: const Rect.fromLTWH(0, 0, 55, 120)), 0);
    grid.rebuild([]);
    expect(risk(), 0);
  });

  test('a prepared hand follows the clearest feasible angular route', () {
    grid.rebuild([const Rect.fromLTWH(58, 45, 6, 12)]);
    final angles = [-.60, -.32, -.04, .24, .52, .80, 1.08];
    final row = [for (final angle in angles) risk(angle: angle)];
    final route = solveGripTrack([row, row]);
    expect(risk(angle: .24), greaterThan(0));
    expect(risk(angle: route.first), 0);
    expect(route.first, route.last);
  });

  test(
    'texture readback is reused per image and unavailable hands fall back',
    () async {
      final store = ArtworkStore();
      addTearDown(store.dispose);
      const settings = ProjectSettings(hand: 2);
      expect(await HandSilhouette.prepare(store, settings), isNull);
      await store.loadHands();
      final mask = await HandSilhouette.prepare(store, settings);
      expect(mask!.samples.length, greaterThan(100));
      expect(await HandSilhouette.prepare(store, settings), same(mask));
      expect(
        await HandSilhouette.prepare(store, const ProjectSettings(hand: 4)),
        isNull,
      );
    },
  );
}
