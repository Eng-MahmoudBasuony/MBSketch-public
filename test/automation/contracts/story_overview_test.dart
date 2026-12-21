import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/automation/domain/direction/cinematic_camera.dart';
import 'package:mbsketch/features/automation/domain/direction/semantic_scene_graph.dart';
import 'package:mbsketch/features/automation/domain/narration/video_script.dart';

void main() {
  for (final mode in ['plot', 'wide', 'brief', 'manual', 'unrelated']) {
    test('graph overview respects $mode framing', () {
      final duration = mode == 'brief' ? 3.0 : 6.0;
      final layers = [
        for (final y in [150.0, 230.0])
          Graphic(
            x: mode == 'wide' ? 35 : 160,
            y: y,
            width: 460,
            height: 65,
            duration: duration / 2,
          ),
      ];
      final manual = CameraMove(start: 0, end: 2, toZoom: 1.05);
      final scene = Scene(
        graphics: layers,
        cameras: [if (mode == 'manual') manual],
        audioClips: [
          SceneAudioClip(
            id: 'narration',
            clip: const AudioClip(name: 'test', data: ''),
            sourceDuration: duration,
            start: 0,
          ),
        ],
      );
      final board = DoodleProject(
        scenes: [scene],
        settings: ProjectSettings(videoWidth: 960, videoHeight: 540),
      );
      final script = VideoScript.parse(
        {
          'title': 'Signal',
          'voice': 'Samantha',
          'scenes': [
            [
              {'text': 'wave frequency', 'layers': 2},
            ],
          ],
        },
        [
          {
            'layers': [{}, {}],
          },
        ],
      );
      final graph = SemanticSceneGraph(layers, {});
      if (mode != 'unrelated') {
        graph.link(0, 1, ObjectRelation.measures);
      }
      final result = directCamera(
        board,
        script,
        [],
        graphs: {0: graph},
      ).scenes.single;
      final moves = result.cameras;
      expect(result.audioClips, scene.audioClips);
      if (mode == 'manual') {
        expect(moves.single, same(manual));
      } else if (mode == 'plot') {
        expect(moves, hasLength(2));
        expect(moves.first.toZoom, closeTo(1.135, .001));
        expect(moves.last.toZoom, 1);
        expect(moves.last.end, lessThanOrEqualTo(duration));
      } else {
        expect(moves, isEmpty);
      }
    });
  }
}
