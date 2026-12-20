import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/automation/domain/direction/speech_diagram.dart';
import 'package:mbsketch/features/automation/domain/direction/speech_layout.dart';
import 'package:mbsketch/features/automation/domain/direction/speech_relations.dart';
import 'package:mbsketch/features/automation/domain/narration/video_script.dart';
import 'package:mbsketch/features/automation/domain/video_storyboard.dart';

import 'storyboard_fixture.dart';

void main() {
  test('future carry anchors stay in place', () {
    final nodes = [Graphic(x: 50, y: 100), Graphic(x: 50, y: 100)];
    final placed = placeSpeechNodes(
      nodes,
      [(from: 0, to: 1, line: 0)],
      const Size(700, 400),
      anchors: {nodes.first.id},
    )!;
    expect(placed.first.rect, nodes.first.rect);
    expect(placed.last.rect.overlaps(placed.first.rect), isFalse);
  });
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Arabic request, attribute and reply share the established pair', () {
    final links = speechRelations(
      [
        (text: 'بين العميل والخادم.', layers: 2),
        (text: 'يُرسل العميل أمر التخزين، ومعه اسم الملف.', layers: 2),
        (text: 'يرد الخادم بأنه مستعد.', layers: 1),
      ],
      {0: 'Laptop', 1: 'Server', 2: 'photo.jpg', 3: 'STOR', 4: '150   Ready'},
    );
    expect(links, [
      (from: 0, to: 3, line: 1),
      (from: 3, to: 1, line: 1),
      (from: 3, to: 2, line: 1),
      (from: 1, to: 4, line: 2),
      (from: 4, to: 0, line: 2),
    ]);
  });
  test('no inferred shortcut or speculative endpoint', () {
    for (final text in [
      'Gateway never calls Ledger',
      'Gateway calls Ledger?',
      'Gateway sends Invoice to Unknown',
      'Gateway sends Invoice',
      'Gateway calls Ledger and Ledger calls Gateway',
      'Gateway calls Gateway',
    ]) {
      expect(
        speechRelations(
          [(text: text, layers: 3)],
          {0: 'Gateway', 1: 'Invoice', 2: 'Ledger'},
        ),
        isEmpty,
        reason: text,
      );
    }
    for (final count in [1, 3]) {
      expect(
        speechRelations(
          [(text: 'Gateway calls Ledger', layers: count)],
          {0: 'Gateway', 1: 'Ledger', if (count == 3) 2: 'Ledger'},
        ),
        isEmpty,
      );
    }
  });
  test('branches, reverse links and repeats follow the speech', () {
    expect(
      speechRelations(
        [
          (
            text: 'API calls Cache. API calls Database. Database calls API. API calls Cache.',
            layers: 3,
          ),
        ],
        {0: 'Cache', 1: 'API', 2: 'Database'},
      ),
      [
        (from: 1, to: 0, line: 0),
        (from: 1, to: 2, line: 0),
        (from: 2, to: 1, line: 0),
      ],
    );
  });
  test('portrait flow reserves unrelated artwork, rejects cramped space', () {
    final nodes = [Graphic(), Graphic(), Graphic(width: 220, height: 80)];
    const links = [(from: 1, to: 0, line: 0)];
    final placed = placeSpeechNodes(nodes, links, const Size(250, 650))!;
    expect(placed[1].y, lessThan(placed[0].y));
    expect(placed[2].rect, nodes[2].rect);
    expect(placed[2].rect.overlaps(placed[1].rect), isFalse);
    expect(placeSpeechNodes(nodes, links, const Size(160, 180)), isNull);
  });
  test(
    'speech reorders scrambled layers without moving cue boundaries',
    () async {
      final rows = [
        scene([
          for (final name in ['Gateway', 'Ledger', 'Invoice'])
            subject(name, 10),
        ]),
      ];
      final project = VideoStoryboard().build(DoodleProject(), rows);
      final script = VideoScript.parse({
        'title': 'Test',
        'voice': 'Samantha',
        'scenes': [
          [
            {'text': 'Gateway', 'layers': 1},
            {'text': 'Gateway sends Invoice to Ledger.', 'layers': 2},
          ],
        ],
      }, rows);
      final input = (project: project, rows: rows as List, script: script);
      final result = await composeSpeech(input, [], () => true);
      expect(result.script.scenes.first.map((l) => l.layers), [1, 4]);
      expect(
        result.script.scenes.first.map((l) => l.text),
        script.scenes.first.map((l) => l.text),
      );
      final graphics = result.project.scenes.first.graphics;
      expect(graphics.map((g) => g.name), [
        'Gateway',
        'Invoice',
        'Path',
        'Ledger',
        'Path',
      ]);
      expect(graphics.first.x, lessThan(graphics[1].x));
      expect(graphics[1].x, lessThan(graphics[3].x));
      expect(project.scenes.first.graphics, hasLength(3));
      for (final i in [2, 4]) {
        expect(graphics[i].sourceJson['FlutterConnection']['routeValid'], true);
      }
    },
  );
}
