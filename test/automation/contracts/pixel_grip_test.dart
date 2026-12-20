import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/grip_track.dart';
import 'package:mbsketch/core/rendering/hand_clearance.dart';
import 'package:mbsketch/core/rendering/ink_hand_painter.dart';
import 'package:mbsketch/core/rendering/ink_mask.dart';
import 'package:mbsketch/core/rendering/timeline.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('transparent gaps survive run merging and overflow falls back', () {
    final data = ByteData(24);
    for (final i in [0, 2, 3, 5]) {
      data.setUint8(4 * i + 3, 255);
    }
    List<Rect>? runs(int limit) =>
        inkRuns(data, 3, 2, const Offset(4, 6), 2, limit);
    expect(runs(2), const [
      Rect.fromLTWH(4, 6, 2, 4),
      Rect.fromLTWH(8, 6, 2, 4),
    ]);
    expect(runs(1), isNull);
    expect(inkRuns(ByteData(4), 1, 1, Offset.zero, 1, 1), isEmpty);
  });

  Future<ScenePlan> frame({bool pixel = true, double rotation = 0}) async {
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final scene = Scene(
      sourceJson: {gripTrackKey: true, pixelGripKey: pixel},
      graphics: [
        Graphic(
          x: 100,
          y: 100,
          width: 200,
          height: 200,
          duration: 1,
          rotation: rotation,
          svg: '<svg width="200" height="200"><path fill="none" stroke="#000" stroke-width="8" d="M10 10H190V190H10Z"/></svg>',
        ),
      ],
    );
    return ScenePlan.build(scene, const ProjectSettings(), store);
  }

  test(
    'a grip inside a hollow frame stays opaque and still fades on ink',
    () async {
      final plan = await frame();
      final legacy = await frame(pixel: false);
      const size = Size(960, 540);
      const shape = (
        palm: Offset(4, 4),
        wrist: Offset(8, 8),
        arm: Offset(0, 1),
        radius: 9.0,
      );
      double risk(ScenePlan scene, Offset point) => handPlacement(
        size,
        1,
        InkHandPose(point, 1),
        scene.graphics,
        1,
        track: GripTrack.forScene(scene, size, shape),
      ).risk;
      const center = Offset(200, 200);
      expect(risk(legacy, center), greaterThan(0));
      expect(risk(plan, center), 0);
      expect(risk(plan, const Offset(110, 190)), greaterThan(0));
      expect(visibleObstacles(plan.graphics, .5), isEmpty);
      expect(
        visibleObstacles(
          plan.graphics,
          1,
          const Rect.fromLTWH(150, 150, 50, 50),
        ),
        isEmpty,
      );
      expect(risk(plan, center), 0);
      expect(legacy.duration, plan.duration);
    },
  );
  test(
    'rotated ink extends past the original box and respects the camera',
    () async {
      final plan = await frame(rotation: .785398);
      final view = const Rect.fromLTWH(190, 60, 20, 22);
      final ink = visibleObstacles(plan.graphics, 1, view);
      expect(ink, isNotEmpty);
      expect(ink.every((r) => r.intersect(view) == r), isTrue);
    },
  );
}
