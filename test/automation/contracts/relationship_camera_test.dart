import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/automation/domain/direction/cinematic_camera.dart';
import 'package:mbsketch/features/automation/domain/direction/scene_connections.dart';
import 'package:mbsketch/features/automation/domain/direction/semantic_scene_graph.dart';
import 'package:mbsketch/features/automation/domain/narration/video_script.dart';

void main() {
  test('a later close-up keeps the earlier object with its caption', () {
    final owner = Graphic(x: 80, y: 25, width: 800, height: 340, duration: 4);
    final label = Graphic(
      x: 400,
      y: 385,
      width: 160,
      height: 55,
      text: 'RAM',
      duration: 4,
    );
    final layers = [owner, label];
    final scene = Scene(
      graphics: layers,
      audioClips: [
        for (final start in [0.0, 4.0])
          SceneAudioClip(
            id: '$start',
            clip: const AudioClip(name: 'voice', data: ''),
            start: start,
            sourceDuration: 4,
          ),
      ],
    );
    final lines = [
      {'text': 'Computer memory', 'layers': 1},
      {'text': 'Notice RAM', 'layers': 1},
    ];
    final script = VideoScript.parse(
      {
        'title': 'Memory',
        'voice': 'Samantha',
        'scenes': [lines],
      },
      [
        {'layers': lines},
      ],
    );
    final board = DoodleProject(
      scenes: [scene],
      settings: ProjectSettings(videoWidth: 960, videoHeight: 540),
    );
    final graph = SemanticSceneGraph(layers, {0: owner.rect})
      ..attachLaterLabels(layers, 1, 2, 'Notice RAM', 20);
    final before = directCamera(board, script, []).scenes.single.cameras.first;
    final after = directCamera(
      board,
      script,
      [],
      graphs: {0: graph},
    ).scenes.single;
    final peak = after.cameras.first;
    expect(peak.toZoom, lessThan(before.toZoom));
    final viewport = Rect.fromCenter(
      center: Offset(peak.toX, peak.toY),
      width: 960 / peak.toZoom,
      height: 540 / peak.toZoom,
    );
    for (final g in layers) {
      expect(viewport.intersect(g.rect), g.rect);
    }
    expect(after.audioClips, scene.audioClips);
    expect(after.cameras.last.end, lessThanOrEqualTo(8));
  });

  test('a reversed connector follows the arrowhead, not reading order', () {
    final layers = [Graphic(), Graphic(), Graphic(x: 110, y: 22)];
    final graph = SemanticSceneGraph(layers, {
      0: const Rect.fromLTWH(0, 0, 100, 80),
      1: const Rect.fromLTWH(200, 0, 100, 80),
    });
    graph.attachArrows(layers, [
      {},
      {},
      {'kind': 'path', 'value': 'M 74 16 L 2 16 M 18 4 L 2 16 L 18 28'},
    ], 25);
    expect(graph.edges.single.from, layers[1].id);
    expect(graph.edges.single.to, layers.first.id);
  });
}
