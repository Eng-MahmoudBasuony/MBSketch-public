import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/export_timeline.dart';
import 'package:mbsketch/core/rendering/timeline.dart';

void main() {
  test('export frame counts match .NET around half-frame boundaries', () {
    final cases = jsonDecode(
      File('test/reference/export_frames.json').readAsStringSync(),
    ) as List;
    expect(cases.length, 360);
    for (final row in cases) {
      final duration = (row['duration'] as num).toDouble();
      final scene = Scene();
      final segment = SceneSegment(
        ScenePlan(scene, [], duration),
        0,
        0,
        Transition.none,
      );
      final plan = ProjectPlan(DoodleProject(scenes: [scene]), [
        segment,
      ], duration);
      expect(exportSceneFrameCount(segment), row['count'], reason: '$row');
      expect(exportFrameCount(plan), row['withHold'], reason: '$row');
      final frames = exportSamples(plan);
      expect(frames.length, row['withHold']);
      expect(frames[frames.length - 16].sceneTime, duration);
      expect(frames.last.sceneTime, duration);
      expect(frames.skip(frames.length - 15).every((f) => f.hideHand), isTrue);
      final transition = SceneSegment(
        ScenePlan(scene, [], duration),
        0,
        duration,
        Transition.crossfade,
      );
      expect(
        exportTransitionFrameCount(transition),
        row['count'],
        reason: '$row',
      );
    }
  });
}
