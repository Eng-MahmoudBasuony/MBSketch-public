import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';

class RecordingRenderer extends DoodleRenderer {
  RecordingRenderer(super.store);
  final painted = <String>[];
  @override
  void paintScene(
    Canvas canvas,
    ProjectSettings settings,
    ScenePlan scene,
    double time, {
    bool editing = false,
    bool completedArtwork = false,
    bool showHand = true,
    bool usePreviewCache = true,
  }) {
    painted.add(scene.scene.id);
    super.paintScene(
      canvas,
      settings,
      scene,
      time,
      editing: editing,
      completedArtwork: completedArtwork,
      showHand: showHand,
      usePreviewCache: usePreviewCache,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'new and reordered scene IDs use one plan snapshot without invalid indices',
    () async {
      final store = ArtworkStore();
      addTearDown(store.dispose);
      final a = Scene(id: 'a'), b = Scene(id: 'b');
      final project = DoodleProject(
        settings: const ProjectSettings(showBrand: false),
        scenes: [a, b],
      );
      final old = await ProjectPlan.build(project, store);
      final renderer = RecordingRenderer(store);
      void paint(ProjectPlan plan, int index, String? id) {
        final recorder = PictureRecorder();
        ScenePainter(
          renderer: renderer,
          plan: plan,
          time: 0,
          editorScene: index,
          editorSceneId: id,
        ).paint(Canvas(recorder), const Size(160, 90));
        recorder.endRecording().dispose();
      }

      // Reproduces the attached log: index 2 against a two-scene old plan.
      paint(old, 2, 'new');
      paint(old, 2, null);
      paint(old, -1, null);
      expect(renderer.painted, isEmpty);
      // A reorder must not silently draw the scene occupying the old index.
      paint(old, 0, 'b');
      expect(renderer.painted, ['b']);
      paint(old, 0, null);
      expect(renderer.painted, ['b', 'a']);
      final updated = await ProjectPlan.build(
        project.copyWith(
          scenes: [
            b,
            a,
            Scene(id: 'new'),
          ],
        ),
        store,
      );
      paint(updated, 2, 'new');
      expect(renderer.painted.last, 'new');
      final first = ScenePainter(
        renderer: renderer,
        plan: old,
        time: 0,
        editorScene: 0,
        editorSceneId: 'a',
      );
      final second = ScenePainter(
        renderer: renderer,
        plan: old,
        time: 0,
        editorScene: 0,
        editorSceneId: 'b',
      );
      expect(second.shouldRepaint(first), isTrue);
    },
  );
}
