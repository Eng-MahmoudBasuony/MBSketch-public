import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/automation/domain/direction/cinematic_camera.dart';
import 'package:mbsketch/features/automation/domain/direction/story_order.dart';
import 'package:mbsketch/features/automation/domain/narration/video_script.dart';

void main() {
  final labels = [
    Graphic(name: 'Client', x: 40, y: 210),
    Graphic(name: 'photo.jpg', x: 340, y: 210),
    Graphic(name: 'Server', x: 700, y: 210),
  ];
  final rows = [
    {'kind': 'text'},
    {'kind': 'sketch'},
    {'kind': 'text'},
  ];
  test('Arabic and English mention order preserves unmentioned slots', () {
    expect(spokenOrder('العميل، والخادِم يستقبل الصُّورة.', labels, rows), [
      0,
      2,
      1,
    ]);
    expect(spokenOrder('Server then client.', labels, rows), [2, 1, 0]);
    expect(spokenOrder('Server then client then photo.', labels, rows), [
      2,
      0,
      1,
    ]);
  });
  test(
    'do not reinterpret negation, ambiguous subjects, geometry or paths',
    () {
      const same = [0, 1, 2];
      for (final line in [
        'No server before client',
        'هل الخادم قبل العميل؟',
        'الخادم لم يرسل الصورة للعميل',
      ]) {
        expect(spokenOrder(line, labels, rows), same);
      }
      const line = 'server then client then photo';
      for (final other in [
        labels.last.copyWith(locked: true),
        labels.last.copyWith(x: 45),
        Graphic(name: 'Client', x: 700, y: 210),
      ]) {
        expect(spokenOrder(line, [...labels.take(2), other], rows), same);
      }
      expect(
        spokenOrder(line, labels, [
          rows.first,
          {'kind': 'path'},
          rows.last,
        ]),
        same,
      );
    },
  );

  test(
    'paired sketches follow their graphics without crossing audio lines',
    () {
      final source = [
        {'layers': rows},
      ];
      final script = VideoScript.parse({
        'title': 'story',
        'voice': 'Majed',
        'scenes': [
          [
            {'text': 'Photo then client', 'layers': 2},
            {'text': 'Server', 'layers': 1},
          ],
        ],
      }, source);
      final scene = Scene(graphics: labels);
      final board = DoodleProject(scenes: [scene]);
      final ordered = orderStory((
        project: board,
        rows: source,
        script: script,
      ), []);
      expect(ordered.project.scenes.single.graphics, [
        labels[1],
        labels[0],
        labels[2],
      ]);
      expect(ordered.rows.single['layers'], [rows[1], rows[0], rows[2]]);
      expect(ordered.script, same(script));
      expect(source.first['layers']!.first['kind'], 'text');
    },
  );

  test('distinct shots stay within the clip and leave a wide line between', () {
    final script = VideoScript.parse(
      {
        'title': 'story',
        'voice': 'Majed',
        'scenes': [
          [
            for (final text in [
              'A means B',
              'Notice this',
              'Transfer complete',
            ])
              {'text': text, 'layers': 1},
          ],
        ],
      },
      [
        {'layers': rows},
      ],
    );
    final scene = Scene(
      graphics: [
        for (final (i, g) in labels.indexed)
          g.copyWith(duration: 5, width: i == 1 ? 960 : 100),
      ],
      audioClips: [
        for (var i = 0; i < 3; i++)
          SceneAudioClip(
            id: '$i',
            clip: const AudioClip(name: 'test', data: ''),
            start: i * 5.0,
            sourceDuration: 5,
          ),
      ],
    );
    final plan = <Map<String, Object>>[];
    final moves = directCamera(
      DoodleProject(scenes: [scene]),
      script,
      plan,
    ).scenes.single.cameras;
    expect(plan.map((p) => p['action']), ['focus', 'wide', 'focus']);
    expect(moves, hasLength(4));
    expect(moves[1].end, lessThanOrEqualTo(5));
    expect(moves[2].start, 10);
    expect(moves.last.end, lessThanOrEqualTo(15));
    expect(moves.last.toZoom, 1);
  });
}
