import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/grip_footprint.dart';
import 'package:mbsketch/core/rendering/grip_track.dart';
import 'package:mbsketch/core/rendering/hand_clearance.dart';
import 'package:mbsketch/core/rendering/ink_hand_painter.dart';
import 'package:mbsketch/core/rendering/timeline.dart';

const shape = (
  palm: Offset(30, 55),
  wrist: Offset(75, 140),
  arm: Offset(.3, .95),
  radius: 25.0,
);
const tip = Offset(300, 160);
const canvasSize = Size(960, 540);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('a clear orientation beats the neutral posture', () {
    final box = Rect.fromCircle(center: tip + shape.wrist, radius: 16);
    expect(gripConflict(shape, tip, 0, 1, [box]), greaterThan(0));
    expect(gripConflict(shape, tip, 1, 1, [box]), 0);
    expect(solveGripTrack([List.filled(7, 0.0)]), [.24]);
    expect(
      solveGripTrack([
        [0, .5, .5, .5, .5, .5, .5],
      ]),
      [-.60],
    );
  });
  test('lookahead limits turns even when the open side reverses', () {
    final costs = [
      for (var n = 0; n < 24; n++)
        [for (var j = 0; j < 7; j++) j == (n < 12 ? 0 : 6) ? 0.0 : 1.0],
    ];
    final route = solveGripTrack(costs);
    expect(route.first, -.60);
    expect(route.last, 1.08);
    for (var i = 1; i < route.length; i++) {
      expect((route[i] - route[i - 1]).abs(), lessThanOrEqualTo(.280001));
    }
    expect(solveGripTrack(costs), route);
  });
  test('seeking restores the pose, clearance is checked before fading', () {
    final pic = PictureRecorder();
    Canvas(pic);
    final art = Artwork(pic.endRecording(), const Size(10, 10), [], []);
    addTearDown(art.picture.dispose);
    final node = Graphic(x: 295, y: 155, width: 10, height: 10);
    final active = GraphicPlan(node, art, 0, 3);
    final obstacle = GraphicPlan(
      Graphic(x: 295, y: 205, width: 70, height: 95),
      art,
      0,
      0,
    );
    final scene = ScenePlan(Scene(), [obstacle, active], 3);
    final track = GripTrack.forScene(scene, canvasSize, shape);
    final first = track.angleAt(.85);
    track.angleAt(2.81);
    expect(track.angleAt(.85), first);
    expect(first, isNot(.24));
    const pose = InkHandPose(tip, 1);
    HandPlacement placement(List<GraphicPlan> graphics) =>
        handPlacement(canvasSize, 1, pose, graphics, .85, track: track);
    expect(placement([]).risk, 0);
    expect(
      placement([
        GraphicPlan(
          Graphic(x: 100, y: 100, width: 500, height: 400),
          art,
          0,
          0,
        ),
      ]).risk,
      greaterThan(0),
    );
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    final before = canvas.getTransform();
    paintClearHand(canvas, canvasSize, 1.54, pose, scene.graphics, .85, () {
      final m = canvas.getTransform();
      expect(m[0] * tip.dx + m[4] * tip.dy + m[12], closeTo(tip.dx, .001));
      expect(m[1] * tip.dx + m[5] * tip.dy + m[13], closeTo(tip.dy, .001));
    }, track: track);
    expect(canvas.getTransform(), orderedEquals(before));
    recorder.endRecording().dispose();
  });
  test('legacy positioning stays fixed without a calibrated track', () {
    final old = handPlacement(canvasSize, 1, const InkHandPose(tip, 1), [], 0);
    expect(old.angle, .24);
    expect(old.scale, .78);
    expect(old.risk, 0);
  });
}
