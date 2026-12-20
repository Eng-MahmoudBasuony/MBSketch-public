import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/board_action.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/stroke_reveal.dart';
import 'package:mbsketch/features/automation/domain/direction/board_director.dart';
import 'package:mbsketch/features/automation/domain/direction/drawing_order.dart';
import 'package:mbsketch/features/automation/domain/narration/video_script.dart';
import 'package:mbsketch/features/automation/domain/video_storyboard.dart';

import 'storyboard_fixture.dart';

Map arrow(int x, bool right) => {
  'kind': 'path',
  'x': x,
  'y': 170,
  'width': 50,
  'height': 20,
  'color': '#222233',
  'seconds': 1,
  'value': right
      ? 'M 2 10 L 48 10 M 38 2 L 48 10 L 38 18'
      : 'M 48 10 L 2 10 M 12 2 L 2 10 L 12 18',
};

DirectedSequence compose({
  bool up = true,
  bool mismatch = false,
  bool blocked = false,
  bool separate = false,
}) {
  final rows = [
    scene([
      {...subject('Laptop', 0), 'y': 150},
      {...subject('Server', 300), 'y': 150},
      arrow(up ? 100 : 250, up),
      {...subject('file', 150), 'y': 140},
      arrow(up ? 250 : 100, mismatch ? !up : up),
      if (blocked) {...subject('wall', 150), 'y': 170},
    ]),
  ];
  final script = VideoScript.parse({
    'title': 'example',
    'voice': 'Samantha',
    'scenes': [
      [
        {'text': 'two devices', 'layers': 2},
        {
          'text': up ? 'Upload a file' : 'Download a file',
          'layers': separate ? 2 : 3,
        },
        if (separate || blocked) {'text': 'next line', 'layers': 1},
      ],
    ],
  }, rows);
  final board = VideoStoryboard().build(DoodleProject(), rows);
  final result = directBoard(board, rows, script);
  return orderTransfers(result.project, rows, script, result.plan);
}

void main() {
  test('same-line devices precede the file without crossing a sentence', () {
    final rows = [
      scene([
        subject('file', 150),
        subject('Server', 300),
        subject('Laptop', 0),
      ]),
    ];
    for (final oneLine in [true, false]) {
      final script = VideoScript.parse({
        'title': 'case',
        'voice': 'Samantha',
        'scenes': [
          [
            {'text': 'Download a file', 'layers': oneLine ? 3 : 1},
            if (!oneLine) {'text': 'the devices', 'layers': 2},
          ],
        ],
      }, rows);
      final board = VideoStoryboard().build(DoodleProject(), rows);
      final result = directBoard(board, rows, script);
      final ordered = orderTransfers(result.project, rows, script, result.plan);
      final graphics = ordered.project.scenes.single.graphics;
      expect(
        graphics.map((g) => g.name),
        oneLine ? ['Server', 'Laptop', 'file'] : ['file', 'Server', 'Laptop'],
      );
      expect(graphics.last.route != null, oneLine);
      expect(
        ordered.rows.single['layers'].map((r) => r['value']),
        graphics.map((g) => g.name),
      );
      expect((rows.single['layers'] as List).first['value'], 'file');
    }
  });
  for (final up in [true, false]) {
    test('connected arrow precedes transfer on the same line, upload=$up', () {
      final result = compose(up: up);
      expect(result.script.scenes.single.map((l) => l.layers), [2, 2]);
      expect(result.rows.single['layers'].last['kind'], 'sketch');
      final scene = DoodleProject.decode(result.project.encode()).scenes.single;
      final g = scene.graphics;
      expect(g, hasLength(4));
      final arrow = g[2], file = g.last;
      final link = arrow.sourceJson['FlutterConnection'];
      expect(link['from'], g[up ? 0 : 1].id);
      expect(link['to'], g[up ? 1 : 0].id);
      expect(file.route, (link['from'], link['to']));
      expect(arrow.rect.top, greaterThan(file.rect.bottom));
      expect(CenterlineInk.parse(arrow.svg), isNotNull);
      expect(arrow.svg, contains('stroke-width="4.0"'));
      final moved = scene.copyWith(
        graphics: [g.first, g[1].copyWith(x: 350), arrow, file],
      );
      expect(moved.graphics[2].width, greaterThan(arrow.width));
    });
  }
  test('conflicting arrows, obstacles and different speech lines keep authored paths', () {
    for (final result in [
      compose(mismatch: true),
      compose(blocked: true),
      compose(separate: true),
    ]) {
      final g = result.project.scenes.single.graphics;
      expect(g[3].route, isNotNull);
      expect(g.where((e) => e.name == 'Path'), hasLength(2));
      expect(
        g.any((e) => e.sourceJson.containsKey('FlutterConnection')),
        false,
      );
    }
  });
}
