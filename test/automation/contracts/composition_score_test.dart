import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/board_action.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/automation/domain/direction/composition_score.dart';
import 'package:mbsketch/features/automation/domain/direction/speech_diagram.dart';
import 'package:mbsketch/features/automation/domain/narration/video_script.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('pen travel skips carried artwork, cost scales with canvas', () {
    final scene = Scene(
      graphics: [
        Graphic(x: 0, y: 0, width: 10, height: 10),
        Graphic(x: 200, y: 200, sourceJson: const {boardKeepKey: 'old'}),
        Graphic(x: 30, y: 40, width: 10, height: 10),
      ],
    );
    final score = CompositionScore.measure(scene, const Size(300, 400));
    expect(score.travel, 50);
    expect(score.bends, 0);
    expect(const CompositionScore(1, 0, 0, 0).cost(const Size(300, 400)), 40);
  });

  test(
    'a request, attribute and reverse reply improve over initial packing',
    () async {
      Graphic box(
        String name,
        double x,
        double y,
        double w,
        double h, {
        bool fixed = false,
      }) => Graphic(
        name: name,
        x: x,
        y: y,
        width: w,
        height: h,
        sourceJson: {if (fixed) boardKeepKey: name},
      );
      final graphics = [
        box('Client', 42, 157, 278, 218, fixed: true),
        box('Server', 690, 142, 230, 226, fixed: true),
        box('Cable', 286, 294, 419, 98, fixed: true),
        box('Title', 60, 32, 486, 54),
        box('Subtitle', 588, 33, 338, 51),
        box('Detail', 50, 170, 152, 29),
        box('Request', 50, 170, 107, 33),
        box('Result', 50, 170, 181, 33),
        box('Caption', 381, 425, 270, 53),
      ];
      final rows = [
        {
          'layers': [
            for (final g in graphics) {'kind': 'text', 'value': g.name},
          ],
        },
      ];
      final script = VideoScript.parse({
        'voice': 'Samantha',
        'title': 'Example',
        'scenes': [
          [
            {'text': 'Between Client and Server.', 'layers': 5},
            {'text': 'Client sends Request with Detail.', 'layers': 2},
            {'text': 'Server replies Result.', 'layers': 2},
          ],
        ],
      }, rows);
      final project = DoodleProject(scenes: [Scene(graphics: graphics)]);
      final plan = <Map<String, Object>>[];
      final result = await composeSpeech(
        (project: project, rows: rows, script: script),
        plan,
        () => true,
      );
      final report = plan.single['composition'] as Map;
      final scores = report['scores'] as List;
      final best = scores[report['selected'] as int];
      expect(report['attempts'], inInclusiveRange(2, 11));
      for (final metric in ['bends', 'estimatedTravel', 'inkLength', 'cost']) {
        expect(best[metric], lessThan(scores.first[metric]), reason: metric);
      }
      final scene = result.project.scenes.single;
      expect(result.script.scenes.single.map((l) => l.layers), [5, 5, 4]);
      expect(
        scene.graphics.take(5).map((g) => g.id),
        graphics.take(5).map((g) => g.id),
      );
      final seen = <String>{};
      for (final g in scene.graphics) {
        final link = g.sourceJson['FlutterConnection'];
        if (link != null) {
          expect(link['routeValid'], true);
          expect(seen, containsAll([link['from'], link['to']]));
        }
        seen.add(g.id);
      }
      expect(
        CompositionScore.measure(scene, project.settings.size).bends,
        best['bends'],
      );
    },
  );
}
