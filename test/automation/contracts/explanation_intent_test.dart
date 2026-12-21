import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/explanatory_motion.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/automation/domain/direction/explanation_plan.dart';
import 'package:mbsketch/features/automation/domain/direction/semantic_scene_graph.dart';
import 'package:mbsketch/features/automation/domain/narration/video_script.dart';
import 'package:mbsketch/features/automation/domain/video_storyboard.dart';

import 'quality_cases.dart';
import 'quality_storyboard.dart';

void main() {
  test('a measured signal needs explicit rising frequency within one cue', () {
    final args = QualityCase.sound.args;
    final rows = args['scenes'] as List;
    final source = VideoStoryboard().build(DoodleProject(), rows);
    final graph = SemanticSceneGraph(source.scenes.single.graphics, const {})
      ..link(1, 2, ObjectRelation.measures);
    Object? effect(String text, {bool split = false}) {
      final script = VideoScript.parse({
        'title': 'test',
        'voice': 'Samantha',
        'scenes': [
          [
            {'text': text, 'layers': split ? 2 : 4},
            if (split) {'text': text, 'layers': 2},
          ],
        ],
      }, rows);
      return planExplanations(source, script, {
        0: graph,
      }, []).scenes.single.sourceJson[explanatoryMotionKey];
    }

    expect(effect('Frequency increases'), isNotNull);
    expect(effect('التردد يزيد'), isNotNull);
    expect(effect('Frequency increases', split: true), isNull);
    for (final text in [
      'Frequency is constant',
      'Frequency decreases',
      'Frequency does not increase',
      'Higher amplitude at constant frequency',
      'هل يزيد التردد؟',
      'يزيد حجم الصوت والتردد ثابت',
    ]) {
      expect(effect(text), isNull, reason: text);
    }
  });
}
