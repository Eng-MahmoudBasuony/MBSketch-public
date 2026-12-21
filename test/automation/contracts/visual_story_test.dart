import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/voice_clock.dart';
import 'package:mbsketch/features/automation/domain/direction/relationship_order.dart';
import 'package:mbsketch/features/automation/domain/direction/semantic_scene_graph.dart';
import 'package:mbsketch/features/automation/domain/direction/visual_story.dart';
import 'package:mbsketch/features/automation/domain/narration/video_script.dart';

Graphic layer(
  int i, {
  double delay = 0,
  bool pause = false,
  bool locked = false,
}) {
  return Graphic(
    x: i * 70.0,
    width: 50,
    height: 45,
    locked: locked,
    duration: 1,
    delay: delay,
    sourceJson: {
      voiceClockKey: {
        'spans': pause
            ? [
                [0, .3],
                [.6, 1],
              ]
            : [
                [0, 1],
              ],
      },
    },
  );
}

SemanticSceneGraph diagram(List<Graphic> items) =>
    SemanticSceneGraph(items, const {})
      ..link(0, 1, ObjectRelation.flowsTo, connector: 2)
      ..link(3, 0, ObjectRelation.labels)
      ..link(4, 1, ObjectRelation.labels);

void main() {
  test('cycles and paint-order conflicts retain authored order', () {
    final items = List.generate(5, layer);
    final graph = diagram(items)
      ..link(1, 0, ObjectRelation.flowsTo, connector: 2);
    expect(relationshipOrder(items, graph), [0, 1, 2, 3, 4]);
    items[3] = items[3].copyWith(x: items[1].x);
    expect(relationshipOrder(items, diagram(items)), [0, 1, 2, 3, 4]);
  });

  for (final mode in ['active', 'locked', 'silence', 'delay', 'negative']) {
    test('relationship order respects narration groups and rows ($mode)', () {
      final items = [
        layer(0, delay: .15),
        layer(1),
        layer(2),
        layer(
          3,
          locked: mode == 'locked',
          pause: mode == 'silence',
          delay: mode == 'delay' ? 0.2 : 0,
        ),
        layer(4),
        layer(5, delay: .18),
      ];
      final scene = Scene(
        graphics: items,
        audioClips: [
          for (final start in [.15, 5.33])
            SceneAudioClip(
              id: '$start',
              clip: const AudioClip(name: 'speech', data: ''),
              start: start,
              sourceDuration: start == .15 ? 5 : 1,
            ),
        ],
      );
      final rows = [
        {
          'layers': [
            for (final g in items) {'kind': 'path', 'id': g.id},
          ],
        },
      ];
      final script = VideoScript.parse({
        'title': 'demo',
        'voice': 'Majed',
        'scenes': [
          [
            {
              'text': mode == 'negative' ? 'لا توجد مراحل' : 'مراحل المعالجة',
              'layers': 5,
            },
            {'text': 'النهاية', 'layers': 1},
          ],
        ],
      }, rows);
      final plan = <Map<String, Object>>[];
      final result = directVisualStory(
        DoodleProject(scenes: [scene]),
        rows,
        script,
        {0: diagram(items)},
        plan,
      );
      final after = result.project.scenes.single;
      final order = mode == 'active' ? [0, 3, 1, 4, 2, 5] : [0, 1, 2, 3, 4, 5];
      for (final (slot, index) in order.indexed) {
        final g = after.graphics[slot];
        expect(g.id, items[index].id);
        expect(g.delay, items[slot].delay);
        expect(g.duration, items[index].duration);
        expect(result.rows.single['layers'][slot]['id'], g.id);
      }
      expect(after.audioClips, scene.audioClips);
      expect(plan.isNotEmpty, mode == 'active');
      expect(scene.graphics[1].id, items[1].id);
    });
  }
}
