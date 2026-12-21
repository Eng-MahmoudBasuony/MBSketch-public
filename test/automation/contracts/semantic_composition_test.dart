import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/automation/domain/direction/scene_readability.dart';
import 'package:mbsketch/features/automation/domain/direction/scene_relation.dart';
import 'package:mbsketch/features/automation/domain/narration/video_script.dart';
import 'package:mbsketch/features/automation/domain/video_storyboard.dart';

import 'quality_cases.dart';
import 'quality_storyboard.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('spatial cues work independently of subject names and language', () {
    expect(sceneRelation('يَدُور القمر حول الكوكب'), SceneRelation.orbit);
    expect(
      sceneRelation('A satellite revolves around Mars.'),
      SceneRelation.orbit,
    );
    expect(
      sceneRelation('The signal amplitude increases'),
      SceneRelation.measurement,
    );
    expect(sceneRelation('تسقط الأوراق'), SceneRelation.descent);
    expect(sceneRelation('Processing pipeline'), SceneRelation.sequence);
    expect(sceneRelation('Then the object falls'), SceneRelation.descent);
  });

  test('ambiguous, negative and conditional speech keeps geometric layout', () {
    for (final text in [
      'هل تسقط الأوراق؟',
      'لا تدور الأرض حوله',
      'if a ball falls',
      'no queue',
      'a queue and its frequency',
      'a rectangle',
    ]) {
      expect(sceneRelation(text), isNull, reason: text);
    }
  });

  for (final sample in QualityCase.values) {
    test('${sample.name} uses only the matching narrated group', () async {
      final store = ArtworkStore();
      addTearDown(store.dispose);
      final args = sample.args;
      final rows = args['scenes'] as List;
      final source = VideoStoryboard().build(
        DoodleProject(
          settings: ProjectSettings(
            videoWidth: sample.width,
            videoHeight: sample.height,
            hand: 2,
          ),
        ),
        rows,
      );
      Future<List<Graphic>> compose([VideoScript? script]) async {
        final result = await composeReadableScenes(
          source,
          store,
          [],
          () => true,
          script: script,
        );
        return result.scenes.single.graphics;
      }

      final baseline = await compose();
      final changed = await compose(VideoScript.parse(args['narration'], rows));
      final negative = VideoScript.parse({
        ...args['narration'] as Map,
        'scenes': [
          [
            {'text': 'هل ${sample.voice}؟', 'layers': baseline.length},
          ],
        ],
      }, rows);
      final fallback = await compose(negative);
      for (final (i, node) in baseline.indexed) {
        expect(fallback[i].rect, node.rect);
        expect(changed[i].id, node.id);
        expect(changed[i].duration, node.duration);
        expect(changed[i].delay, node.delay);
        if (node.text == null) expect(changed[i].rect, node.rect);
      }
      switch (sample) {
        case QualityCase.orbit:
          expect(changed[4].x, greaterThan(changed[3].rect.right));
          expect(changed[4].rect.right, lessThan(changed[2].x));
        case QualityCase.queue:
          for (final i in [6, 7, 8]) {
            expect(changed[i].y, closeTo(changed[6].y, .01));
            expect(changed[i].y, greaterThan(changed[i - 5].rect.bottom));
          }
        case QualityCase.rain:
          expect(changed[4].y, greaterThan(changed[2].rect.bottom));
          expect(changed[4].rect.bottom, lessThan(changed[5].y));
        case QualityCase.sound:
          expect(changed.last.y, lessThan(baseline.last.y));
      }
    });
  }
}
