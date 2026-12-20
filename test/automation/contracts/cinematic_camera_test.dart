import 'dart:ui';

import 'package:mbsketch/features/automation/domain/direction/focus_cue.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/camera_timeline.dart';
import 'package:mbsketch/features/automation/domain/direction/cinematic_camera.dart';
import 'package:mbsketch/features/automation/domain/direction/visual_hierarchy.dart';
import 'package:mbsketch/features/automation/domain/narration/video_script.dart';

const clip = SceneAudioClip(
  id: 'audio',
  clip: AudioClip(name: 'speech', data: ''),
  start: 2,
  sourceDuration: 5,
);
const canvas = Size(960, 540);
const cue = (line: 0, target: Offset(750, 100), priority: 4);
void main() {
  test(
    'camera holds focus and returns to overview inside the speech window',
    () {
      const content = Rect.fromLTRB(55, 35, 860, 448);
      final moves = focusMoves(canvas, content, cue, clip);
      final camera = CameraTimeline(moves);
      expect(moves, hasLength(2));
      expect(moves.first.end, lessThan(moves.last.start));
      expect(camera.resolve(canvas, 4).scale, greaterThan(1));
      for (var frame = 0; frame <= 240; frame++) {
        final state = camera.resolve(canvas, frame / 30);
        if (frame <= 60 || frame >= 210) {
          expect(state.scale, closeTo(1, 1e-8));
          expect(state.translate.distance, lessThan(1e-8));
        }
        for (final p in [content.topLeft, content.bottomRight]) {
          expect(
            (Offset.zero & canvas)
                .deflate(10)
                .contains(p * state.scale + state.translate),
            true,
          );
        }
      }
    },
  );
  test('camera cannot extend ink into the final hold', () {
    final moves = focusMoves(
      canvas,
      const Rect.fromLTWH(55, 40, 800, 400),
      cue,
      clip,
      drawingEnd: 6.8,
    );
    expect(moves.last.end, closeTo(6.8, 1e-9));
  });
  test('tight boards and short lines stay wide', () {
    expect(focusMoves(canvas, Offset.zero & canvas, cue, clip), isEmpty);
    expect(
      focusMoves(
        canvas,
        const Rect.fromLTWH(50, 50, 200, 200),
        cue,
        clip,
        drawingEnd: 3,
      ),
      isEmpty,
    );
  });
  test(
    'Arabic emphasis wins over a definition and authored cameras survive',
    () {
      final scene = Scene(
        graphics: [Graphic(x: 200), Graphic(x: 500)],
        audioClips: [clip, clip.copyWith(start: 8)],
      );
      final rows = [
        {
          'layers': [{}, {}],
        },
      ];
      final script = VideoScript.parse({
        'title': 'demo',
        'voice': 'Majed',
        'scenes': [
          [
            {'text': 'هذا هو المثال', 'layers': 1},
            {'text': 'تَذَكَّرْ، النتيجة', 'layers': 1},
          ],
        ],
      }, rows);
      expect(strongestCue(scene, script.scenes.single)?.line, 1);
      final camera = CameraMove();
      final board = DoodleProject(
        scenes: [
          scene.copyWith(cameras: [camera]),
        ],
      );
      expect(
        directCamera(board, script, []).scenes.single.cameras.single,
        same(camera),
      );
    },
  );
  test('only spoken hubs scale, spacing and anchors survive', () {
    final nodes = [
      for (final label in ['A', 'B', 'C', 'D'])
        Graphic(text: label, width: 80, height: 30, fontSize: 20, x: 20, y: 20),
    ];
    final updated = emphasizeLabels(
      nodes,
      [
        (from: 0, to: 1, line: 0),
        (from: 1, to: 2, line: 0),
        (from: 1, to: 3, line: 0),
      ],
      {1, 2, 3},
      [(text: 'A sends B with D to C', layers: 4)],
      canvas,
      {nodes.first.id},
    )!;
    expect(updated.first.rect, nodes.first.rect);
    expect(updated[1].fontSize, greaterThan(nodes[1].fontSize));
    expect(updated.last.fontSize, nodes.last.fontSize);
    expect(readableGap(updated, {1, 2, 3}), true);
    expect(readableGap(nodes, {1, 2, 3}), false);
  });
}
