import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/trace_finish.dart';
import 'package:mbsketch/features/automation/domain/direction/video_production.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/automation/domain/direction/diagram_arrow.dart';
import 'package:mbsketch/features/automation/domain/direction/diagram_graph.dart';
import 'package:mbsketch/features/automation/domain/direction/diagram_layout.dart';
import 'package:mbsketch/features/automation/domain/video_storyboard.dart';

import 'storyboard_fixture.dart';

Map<String, Object> arrow(int x, int y, {bool vertical = false}) => {
  'kind': 'path',
  'x': x,
  'y': y,
  'width': vertical ? 20 : 180,
  'height': vertical ? 130 : 20,
  'value': vertical
      ? 'M 10 4 L 10 126 M 3 114 L 10 126 L 17 114'
      : 'M 4 10 L 176 10 M 164 3 L 176 10 L 164 17',
  'color': '#292047',
  'seconds': 1,
};

List diagram() => [
  arrow(120, 100),
  {...subject('B', 300), 'y': 70},
  arrow(340, 150, vertical: true),
  {...subject('C', 300), 'y': 280},
  {...subject('A', 20), 'y': 70},
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'expanded sketches attach to finishes and repeated boards keep routes',
    () async {
      final rows = [scene(diagram()), scene(diagram())];
      final source = VideoStoryboard().build(DoodleProject(), rows);
      final store = ArtworkStore();
      addTearDown(store.dispose);
      final (video, _) = await produceBoard(
        source,
        rows,
        store,
        () => true,
        autoDirection: true,
      );
      for (final board in video.scenes) {
        final nodes = {for (final g in board.graphics) g.id: g};
        final links = board.graphics.where(
          (g) => g.sourceJson['FlutterConnection'] != null,
        );
        expect(links, hasLength(2));
        for (final g in links) {
          final link = g.sourceJson['FlutterConnection'];
          expect(link['routeValid'], true);
          for (final key in ['from', 'to']) {
            final node = nodes[link[key]]!;
            if (board == video.scenes.first) {
              expect(node.sourceJson[traceFinishKey], true);
            }
          }
        }
      }
    },
  );
  test('directed cycle with branch stays complete without a shortcut', () {
    final edges = [
      (layer: 0, from: 2, to: 4),
      (layer: 1, from: 4, to: 2),
      (layer: 3, from: 2, to: 5),
    ];
    final order = diagramOrder(edges, [6])!;
    expect(order.toSet(), {0, 1, 2, 3, 4, 5});
    for (final e in edges) {
      expect(order.indexOf(e.from), lessThan(order.indexOf(e.layer)));
      expect(order.indexOf(e.to), lessThan(order.indexOf(e.layer)));
    }
    expect(diagramOrder(edges, [3, 3]), isNull);
  });
  test('an ambiguous endpoint or plain line cannot create a relationship', () {
    final rows = diagram()..add({...subject('A2', 20), 'y': 70});
    final project = VideoStoryboard().build(DoodleProject(), [scene(rows)]);
    expect(diagramEdges(project.scenes.single.graphics, rows), isEmpty);
    expect(readArrow({...arrow(0, 0), 'value': 'M 1 1 L 3 2 L 5 1'}), isNull);
    expect(
      readArrow({
        ...arrow(0, 0),
        'value': 'M 0 0 L 20 20 M 10 20 L 20 20 L 20 10',
      }),
      isNotNull,
    );
  });
  test(
    'traceable graph orders nodes, avoids an obstacle and reloads',
    () async {
      final rows = diagram()..add({...subject('Barrier', 160), 'y': 70});
      final source = VideoStoryboard().build(DoodleProject(), [scene(rows)]);
      final actions = <Map<String, Object>>[];
      final result = await layoutDiagrams(
        source,
        [scene(rows)],
        null,
        actions,
        () => true,
      );
      expect(actions.single['action'], 'diagram');
      final g = DoodleProject.decode(result.project.encode())
          .scenes
          .single
          .graphics;
      expect(g.map((e) => e.name), ['A', 'B', 'Path', 'C', 'Path', 'Barrier']);
      final first = g[2].sourceJson['FlutterConnection'];
      expect(first['from'], g.first.id);
      expect(first['to'], g[1].id);
      expect(first['resolvedPath'].length, greaterThan(2));
      expect(g[4].sourceJson['FlutterConnection']['to'], g[3].id);
      expect(source.scenes.single.graphics.first.name, 'Path');
      expect(result.rows.first['layers'].first['value'], 'A');
    },
  );
  test('fully blocked layout preserves all authored paths', () async {
    final rows = diagram()
      ..add({
        'kind': 'path',
        'value': 'M 0 0 L 40 540',
        'x': 180,
        'y': 0,
        'width': 40,
        'height': 540,
        'seconds': 1,
        'color': '#292047',
      });
    final source = VideoStoryboard().build(DoodleProject(), [scene(rows)]);
    final actions = <Map<String, Object>>[];
    final result = await layoutDiagrams(
      source,
      [scene(rows)],
      null,
      actions,
      () => true,
    );
    expect(actions.single['reason'], 'noClearRoute');
    expect(result.project.toJson(), source.toJson());
  });
}
