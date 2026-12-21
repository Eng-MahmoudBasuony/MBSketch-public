import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/grip_footprint.dart';
import 'package:mbsketch/core/rendering/grip_track.dart';
import 'package:mbsketch/core/rendering/hand_clearance.dart';
import 'package:mbsketch/core/rendering/hand_contact.dart';
import 'package:mbsketch/core/rendering/hand_passage.dart';
import 'package:mbsketch/core/rendering/letter_strokes.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/scene_wrist.dart';
import 'package:mbsketch/core/rendering/timeline.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const settings = ProjectSettings(hand: 2);
  late ArtworkStore store;
  setUp(() async {
    store = ArtworkStore();
    await store.loadHands();
  });
  tearDown(() => store.dispose());

  Future<ScenePlan> build({
    double padding = .2,
    bool enabled = true,
    double x = 320,
  }) => ScenePlan.build(
    Scene(
      graphics: [
        Graphic(
          text: 'تردد',
          font: 'Noto Sans Arabic',
          x: x,
          y: 150,
          width: 260,
          height: 70,
          fontSize: 48,
          delay: padding,
          duration: 1,
          sourceJson: const {writingKey: automaticGuide},
        ),
      ],
      holdDuration: padding,
      sourceJson: {
        handClearanceKey: true,
        gripTrackKey: true,
        handContactKey: enabled,
      },
    ),
    settings,
    store,
  );

  HandPassage? sample(ScenePlan scene, double time) {
    final view = gripViewport(scene, settings.size, time);
    final shape = gripShape(store, settings)!;
    final track = GripTrack.forScene(scene, settings.size, shape);
    return handPassage(scene, track, view, time, 30);
  }

  test(
    'arrival and lift meet the actual ink and leave the drawing clock alone',
    () async {
      final scene = await build();
      final layer = scene.graphics.single;
      final ink = layer.motion!;
      expect(scene.duration, closeTo(1.4, 1e-8));
      final first = sample(scene, layer.start - 1e-7)!;
      final last = sample(scene, layer.playbackEnd)!;
      expect(
        (first.pose.point - boardTip(layer, ink.at(0))).distance,
        lessThan(.001),
      );
      expect(last.pose.point, boardTip(layer, ink.at(1)));
      expect(first.turn, closeTo(0, .0001));
      expect(last.turn, 0);
      expect(first.pose.scale, closeTo(.55, .0001));
      expect(sample(scene, 0), isNull);
      expect(sample(scene, .6), isNull);
      expect(sample(scene, scene.duration), isNull);
      expect(
        sample(scene, 1.3)!.pose.point.dy,
        greaterThan(last.pose.point.dy),
      );
      expect(sample(scene, .1)!.pose.point, sample(scene, .1)!.pose.point);
    },
  );

  test('less than three spare frames never displace a stroke', () async {
    final scene = await build(padding: .06);
    expect(sample(scene, .03), isNull);
    expect(sample(scene, 1.08), isNull);
  });

  test('only directed hand playback changes the empty margins', () async {
    final scene = await build();
    final legacy = await build(enabled: false);
    final renderer = DoodleRenderer(store);
    Future<List<int>> pixels(
      ScenePlan plan,
      double time, {
      bool hand = true,
      bool cache = true,
    }) async {
      final recorder = PictureRecorder();
      renderer.paintScene(
        Canvas(recorder)..scale(.25),
        settings,
        plan,
        time,
        showHand: hand,
        usePreviewCache: cache,
      );
      final pic = recorder.endRecording();
      final image = await pic.toImage(240, 135);
      final bytes = (await image.toByteData())!.buffer.asUint8List().toList();
      image.dispose();
      pic.dispose();
      return bytes;
    }

    for (final time in [.14, 1.25]) {
      final visible = await pixels(scene, time);
      final clean = await pixels(scene, time, hand: false);
      expect(visible, isNot(equals(clean)));
      expect(await pixels(legacy, time), clean);
      expect(await pixels(scene, time, cache: false), visible);
    }
    for (final time in [0.0, scene.duration]) {
      expect(await pixels(scene, time), await pixels(scene, time, hand: false));
    }
  });

  test('the lifted tip does not cross the right edge and reappear', () async {
    final plan = await build(padding: .5);
    final anchor = sample(plan, 1.5)!.pose.point;
    final x = 320 + settings.size.width - 65 - anchor.dx;
    final near = await build(padding: .5, x: x);
    for (var i = 0; i < 40; i++) {
      final pose = sample(near, 1.5 + i / 120);
      if (pose == null) break;
      expect(pose.pose.point.dx, lessThan(settings.size.width));
    }
  });
}
