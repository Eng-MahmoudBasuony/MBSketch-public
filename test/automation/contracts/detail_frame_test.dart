import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/board_action.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/board_motion.dart';
import 'package:mbsketch/core/rendering/hand_clearance.dart';
import 'package:mbsketch/core/rendering/ink_hand_painter.dart';
import 'package:mbsketch/features/automation/domain/direction/detail_frame.dart';

import 'package:mbsketch/features/automation/domain/direction/cinematic_camera.dart';
import 'package:mbsketch/features/automation/domain/narration/video_script.dart';

void main() {
  test('a previous title cannot be cut in half during the held shot', () {
    Graphic label(String text, double x, double y, double width) =>
        Graphic(text: text, x: x, y: y, width: width, height: 60, duration: 4);
    SceneAudioClip clip(double start) => SceneAudioClip(
      id: '$start',
      clip: const AudioClip(name: 'a', data: ''),
      start: start,
      sourceDuration: 4,
    );
    final scene = Scene(
      graphics: [
        label('Heading', 20, 120, 910),
        label('Subject', 410, 240, 130),
      ],
      audioClips: [clip(0), clip(4)],
    );
    final lines = [
      for (final text in ['First', 'Remember this'])
        {'text': text, 'layers': 1},
    ];
    final script = VideoScript.parse(
      {
        'title': 'title',
        'voice': 'Majed',
        'scenes': [lines],
      },
      [
        {'layers': lines},
      ],
    );
    final board = DoodleProject(scenes: [scene]);
    expect(directCamera(board, script, []).scenes.single.cameras, isEmpty);
  });

  const cue = (line: 1, target: Offset(450, 190), priority: 4);
  test('detail framing excludes context but keeps active labels and paths', () {
    final label = Graphic(x: 400, y: 100, width: 100, height: 40);
    final arrow = Graphic(x: 510, y: 120, width: 170, height: 25);
    final scene = Scene(graphics: [Graphic(), label, arrow]);
    final box = detailFrame(scene, [
      (text: 'intro', layers: 1),
      (text: 'focus', layers: 2),
    ], cue);
    expect(box, label.rect.expandToInclude(arrow.rect));
  });
  test(
    'transfer envelope includes docks and lifted image in both directions',
    () {
      final a = Graphic(x: 20, y: 140, width: 220, height: 230);
      final b = Graphic(x: 690, y: 150, width: 200, height: 200);
      for (final (from, to) in [(a, b), (b, a)]) {
        final file = Graphic(
          x: 400,
          y: 90,
          width: 160,
          height: 120,
          sourceJson: {
            boardMoveKey: [from.id, to.id],
            boardArrowKey: true,
          },
        );
        final scene = Scene(graphics: [a, b, file]);
        final box = detailFrame(scene, [
          (text: 'actors', layers: 2),
          (text: 'send', layers: 1),
        ], cue).inflate(.001);
        for (final device in [a, b]) {
          final inset = Offset(device.width * .25, 0);
          expect(box.contains(device.rect.centerLeft + inset), isTrue);
          expect(box.contains(device.rect.centerRight - inset), isTrue);
        }
        Offset dock(double t) =>
            transferPosition(from.rect, to.rect, t, above: true);
        for (var i = 0; i <= 100; i++) {
          final p = i / 100, t = p * p * (3 - 2 * p), lift = 4 * t * (1 - t);
          final center =
              dock(p) +
              (Offset(
                        (a.rect.center.dx + b.rect.center.dx) / 2,
                        file.rect.center.dy,
                      ) -
                      dock(.5)) *
                  lift;
          final half =
              Offset(file.width, file.height) * ((.36 + .52 * lift) / 2);
          expect(
            box.contains(center - half) && box.contains(center + half),
            true,
          );
        }
      }
    },
  );
  test('crowding responds to obstacles in front of the nib only', () {
    const tip = Offset(200, 200);
    expect(gripClearance(tip, 200, []), 200);
    expect(gripClearance(tip, 200, [const Rect.fromLTWH(0, 0, 50, 50)]), 200);
    expect(
      gripClearance(tip, 200, [const Rect.fromLTWH(210, 220, 40, 40)]),
      lessThan(50),
    );
  });
  test('hand transform retains exact nib position and restores canvas', () {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    const tip = Offset(355, 112);
    final before = canvas.getTransform();
    for (final zoom in [1.0, 1.54, 1.1, 1.54]) {
      paintClearHand(
        canvas,
        const Size(960, 540),
        zoom,
        const InkHandPose(tip, 1),
        [],
        0,
        () {
          final m = canvas.getTransform();
          expect(m[0] * tip.dx + m[4] * tip.dy + m[12], closeTo(tip.dx, .001));
          expect(m[1] * tip.dx + m[5] * tip.dy + m[13], closeTo(tip.dy, .001));
        },
      );
      expect(canvas.getTransform(), orderedEquals(before));
    }
    recorder.endRecording().dispose();
  });
}
