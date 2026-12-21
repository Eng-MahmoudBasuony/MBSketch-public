import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/artwork_placement.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/automation/domain/direction/scene_readability.dart';
import 'package:mbsketch/features/automation/domain/editor_edits.dart';
import 'package:mbsketch/features/automation/domain/video_storyboard.dart';

import 'desktop_session.dart';
import 'quality_cases.dart';
import 'quality_storyboard.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final rows = QualityCase.orbit.args['scenes'] as List;
  final original = VideoStoryboard().build(DoodleProject(), rows);

  test(
    'reserves room for the wrist while keeping the subject and clock',
    () async {
      final store = ArtworkStore();
      addTearDown(store.dispose);
      final actions = <Map<String, Object>>[];
      final result = await composeReadableScenes(
        original,
        store,
        actions,
        () => true,
      );
      final before = original.scenes.single.graphics;
      final after = result.scenes.single.graphics;
      expect(after.last.y, lessThan(before.last.y));
      expect(after.last.x, greaterThan(after[2].rect.right));
      expect(after.last.text, 'الشمس');
      expect(actions.single['action'], 'composeCaptions');
      for (final (i, g) in before.indexed) {
        expect(after[i].id, g.id);
        expect(after[i].duration, g.duration);
        expect(after[i].delay, g.delay);
        if (g.text == null) expect(after[i], same(g));
      }
    },
  );

  test(
    'locked captions are preserved and stale plans cannot publish',
    () async {
      final store = ArtworkStore();
      addTearDown(store.dispose);
      final scene = original.scenes.single;
      final items = [...scene.graphics];
      items.last = items.last.copyWith(locked: true);
      final project = original.copyWith(
        scenes: [scene.copyWith(graphics: items)],
      );
      final result = await composeReadableScenes(
        project,
        store,
        [],
        () => true,
      );
      expect(result.scenes.single.graphics.last, same(items.last));
      await expectLater(
        composeReadableScenes(project, store, [], () => false),
        throwsA(isA<EditFailure>()),
      );
    },
  );

  for (final sample in QualityCase.values) {
    test(
      '${sample.name} preserves fitted letter height after replanning',
      () async {
        final store = ArtworkStore();
        addTearDown(store.dispose);
        final settings = ProjectSettings(
          videoWidth: sample.width,
          videoHeight: sample.height,
          hand: 2,
        );
        final source = VideoStoryboard().build(
          DoodleProject(settings: settings),
          sample.args['scenes'] as List,
        );
        final result = await composeReadableScenes(
          source,
          store,
          [],
          () => true,
        );
        Future<ScenePlan> plan(DoodleProject project) =>
            ScenePlan.build(project.scenes.single, settings, store);
        double height(GraphicPlan layer) {
          final art = layer.artwork;
          return art.letterHeight! *
              placedArtwork(layer.graphic, art.size).scale;
        }

        final before = await plan(source);
        final after = await plan(result);
        if (sample == QualityCase.queue) {
          final labels = result.scenes.single.graphics;
          expect(labels.last.y, closeTo(labels[6].y, 2));
        }
        for (final (i, layer) in before.graphics.indexed) {
          if (layer.graphic.text == null) continue;
          final next = after.graphics[i];
          expect(
            height(next),
            greaterThanOrEqualTo(height(layer) - .01),
            reason: layer.graphic.text,
          );
          final box = next.graphic.rect;
          expect(box.left, greaterThanOrEqualTo(0));
          expect(box.right, lessThanOrEqualTo(settings.size.width));
        }
      },
    );
  }

  for (final enabled in [false, true]) {
    test('create_video autoDirection=$enabled preserves undo', () async {
      final source = DoodleProject();
      final session = await DesktopSession.open(
        access: EditAccess.full,
        project: source,
      );
      final ctx = (await session.call(
        'get_editor_context',
      ))['structuredContent'];
      final result = await session.call(
        'create_video',
        args: {
          'snapshotId': ctx['snapshotId'],
          'autoDirection': enabled,
          'scenes': rows,
        },
      );
      expect(result['structuredContent']['status'], 'applied');
      final items = session.editor.state.project.scenes.single.graphics;
      expect(items.last.y < 418, enabled);
      session.editor.undo();
      expect(session.editor.state.project.toJson(), source.toJson());
    }, skip: !Platform.isMacOS);
  }
}
