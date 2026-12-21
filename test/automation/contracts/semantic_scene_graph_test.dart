import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/automation/domain/direction/scene_connections.dart';
import 'package:mbsketch/features/automation/domain/direction/scene_readability.dart';
import 'package:mbsketch/features/automation/domain/direction/semantic_scene_graph.dart';
import 'package:mbsketch/features/automation/domain/narration/video_script.dart';
import 'package:mbsketch/features/automation/domain/video_storyboard.dart';

import 'quality_cases.dart';
import 'quality_storyboard.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final sample in QualityCase.values) {
    test('${sample.name} preserves owner IDs through layout', () async {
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
      final graphs = <int, SemanticSceneGraph>{};
      final board = await composeReadableScenes(
        source,
        store,
        [],
        () => true,
        graphs: graphs,
        rows: rows,
        script: VideoScript.parse(args['narration'], rows),
      );
      final items = board.scenes.single.graphics;
      final graph = graphs[0]!;
      void owns(int subject, int label) =>
          expect(graph.owner(items[label].id), items[subject].id);
      void edge(int from, int to, ObjectRelation kind, [int? connector]) {
        expect(
          graph.edges,
          contains((
            from: items[from].id,
            to: items[to].id,
            kind: kind,
            connector: connector == null ? null : items[connector].id,
          )),
        );
      }

      switch (sample) {
        case QualityCase.orbit:
          owns(3, 4);
          owns(2, 5);
          edge(3, 2, ObjectRelation.orbits, 1);
          expect(
            items[4].x - items[3].rect.right,
            lessThan(items[2].x - items[4].rect.right),
          );
        case QualityCase.rain:
          owns(2, 4);
          owns(2, 5);
          edge(1, 2, ObjectRelation.fallsTo);
          edge(2, 3, ObjectRelation.fallsTo);
        case QualityCase.sound:
          owns(1, 3);
          edge(1, 2, ObjectRelation.measures);
        case QualityCase.queue:
          for (var i = 1; i <= 3; i++) {
            owns(i, i + 5);
          }
          edge(1, 2, ObjectRelation.flowsTo, 4);
          edge(2, 3, ObjectRelation.flowsTo, 5);
          final frame = graph.protect(items[4].rect, items, 4, 5);
          expect(frame, items[1].rect.expandToInclude(items[2].rect));
      }
    });
  }

  test('a later caption protects its owner without exposing future layers', () {
    final layers = [
      Graphic(x: 10, y: 10, width: 100, height: 80),
      Graphic(x: 20, y: 100, width: 80, height: 30, text: 'Data'),
      Graphic(x: 400, y: 10, width: 100, height: 80),
    ];
    final graph = SemanticSceneGraph(layers, {
      0: layers[0].rect,
      2: layers[2].rect,
    });
    graph.attachLaterLabels(layers, 1, 2, 'Notice Data', 15);
    expect(graph.owner(layers[1].id), layers.first.id);
    graph.link(0, 2, ObjectRelation.flowsTo);
    final frame = graph.protect(layers[1].rect, layers, 1, 2);
    expect(frame, layers.first.rect.expandToInclude(layers[1].rect));
    expect(graph.protect(layers.first.rect, layers, 0, 1), layers.first.rect);
  });

  test('ambiguous arrow endpoints and caption owners stay unbound', () {
    final items = [
      Graphic(),
      Graphic(),
      Graphic(x: 110, y: 22),
      Graphic(),
      Graphic(x: 10, y: 95, width: 80, height: 30, text: 'Label'),
    ];
    const box = Rect.fromLTWH(0, 0, 100, 80);
    final graph = SemanticSceneGraph(items, {
      0: box,
      1: box,
      3: box.shift(const Offset(200, 0)),
    });
    final rows = [{}, {}, QualityCase.queue.layers[4], {}, {}];
    graph.attachArrows(items, rows, 25);
    graph.attachLaterLabels(items, 4, 5, 'Label', 15);
    expect(graph.edges, isEmpty);
  });

  test('an authored arrow protects both endpoints only once drawn', () {
    final left = Graphic(x: 0, width: 60);
    final right = Graphic(x: 300, width: 60);
    final arrow = Graphic(
      x: 70,
      width: 210,
      sourceJson: {
        'FlutterConnection': {'from': left.id, 'to': right.id, 'arrow': true},
      },
    );
    final layers = [left, right, arrow];
    final graph = SemanticSceneGraph.connected(layers);
    expect(graph.protect(right.rect, layers, 1, 2), right.rect);
    final frame = graph.protect(arrow.rect, layers, 2, 3);
    expect(frame.left, left.x);
    expect(frame.right, right.rect.right);
    expect(SemanticSceneGraph.connected([right, arrow]).edges, isEmpty);
  });
}
