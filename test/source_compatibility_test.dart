import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart' show TextSelection;
import 'package:mbsketch/features/text_editing/presentation/text_editor/formatted_text_controller.dart';
import 'package:mbsketch/core/rendering/timeline_layout.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/library/data/built_in_templates.dart';
import 'package:mbsketch/features/project_files/data/project_importer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Map<String, dynamic> fixture() => {
    'Title': 'Original',
    'CreatedOn': '2026-01-01T12:00:00',
    'AudioPath': r'C:\media\music.wav',
    'AudioVolume': 35,
    'AudioTrimStart': 2,
    'AudioTrimEnd': 5,
    'Settings': {'HandStyle': 5, 'CustomHandImagePath': r'C:\media\hand.png'},
    'Scenes': [
      {
        'Name': '1',
        'Index': 1,
        'VoiceoverPath': 'voice.wav',
        'VoiceoverTrimStart': 1,
        'Graphics': [
          {
            '\$type': 'text',
            'RawText': 'ABCD',
            'ResizeRatio': 2,
            'SelectedFontWeight': {},
            'FormatRuns': [
              {'Start': 1, 'Length': 2, 'IsBold': true},
            ],
          },
        ],
      },
      {'Name': '+', 'Index': 2},
    ],
  };
  test('italic vector contours lean right toward the top', () async {
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final art = await store.load(
      Graphic(text: 'I', fontSize: 100, italic: true),
    );
    double centre(double y) {
      final xs = [
        for (var x = 0.0; x < art.size.width; x += .25)
          if (art.paths.single.contains(ui.Offset(x, y))) x,
      ];
      expect(xs, isNotEmpty);
      return (xs.first + xs.last) / 2;
    }

    expect(
      centre(art.size.height * .2),
      greaterThan(centre(art.size.height * .8)),
    );
  });
  test(
    'editing formatted text preserves unaffected runs and selection formatting',
    () {
      final controller = FormattedTextController(
        Graphic(
          text: 'ABCD',
          formatRuns: [const TextFormatRun(start: 1, length: 2, bold: true)],
        ),
      );
      addTearDown(controller.dispose);
      controller.text = 'AXBCD';
      var runs = resolveTextRuns(controller.text, controller.runs);
      expect(runs.where((r) => r.bold).fold(0, (n, r) => n + r.length), 3);
      controller.selection = const TextSelection(
        baseOffset: 2,
        extentOffset: 3,
      );
      controller.apply('bold', false);
      controller.apply('underline', true);
      runs = resolveTextRuns(controller.text, controller.runs);
      final selected = runs.singleWhere((r) => r.start == 2);
      expect(selected.bold, false);
      expect(selected.underline, true);
      controller.text = 'ABCD';
      expect(controller.runs.every((r) => r.start + r.length <= 4), true);
    },
  );
  test('timeline uses source width floor, transition gap, and nice ruler intervals', () {
    final p = DoodleProject(
      settings: const ProjectSettings(transition: Transition.crossfade),
      scenes: [
        Scene(),
        Scene(graphics: [Graphic(duration: 10)]),
      ],
    );
    final layout = TimelineLayout(p, 1);
    expect(layout.cards.first.width, 160);
    expect(layout.cards.first.gap, 24);
    expect(layout.cards.last.x, 184);
    expect(layout.cards.last.width, 400);
    expect(layout.realWidth, 584);
    expect(layout.tickInterval, 2);
    expect(TimelineLayout(p, .25).cards.first.width, 40);
  });
  test(
    'original fields, runs and add-scene sentinel survive editing and reopen',
    () {
      var p = DoodleProject.decode(jsonEncode(fixture()));
      final g = p.scenes.single.graphics.single.copyWith(x: 43);
      p = p.copyWith(
        title: 'Edited',
        scenes: [
          p.scenes.single.copyWith(graphics: [g]),
        ],
      );
      final j = p.toJson();
      expect(j['CreatedOn'], '2026-01-01T12:00:00');
      expect(j['AudioPath'], r'C:\media\music.wav');
      expect(j['Settings']['CustomHandImagePath'], r'C:\media\hand.png');
      expect(j['Scenes'].last['Name'], '+');
      final graphic = j['Scenes'][0]['Graphics'][0];
      expect(graphic['ResizeRatio'], 2);
      expect(graphic['SelectedFontWeight'], isEmpty);
      expect(graphic['FormatRuns'][0]['IsBold'], true);
      expect(graphic['X'], 43);
      expect(DoodleProject.decode(p.encode()).scenes.length, 1);
      expect(
        () => g.sourceJson['FormatRuns'][0]['Start'] = 99,
        throwsUnsupportedError,
      );
    },
  );
  test(
    'linked media imports original trim and volume and reports missing assets',
    () async {
      final requested = <String>[];
      final result = await importProject(jsonEncode(fixture()), (path) async {
        requested.add(path);
        return path.endsWith('hand.png') ? null : Uint8List.fromList([1, 2, 3]);
      });
      expect(requested.length, 3);
      expect(result.warnings.single, contains('hand.png'));
      expect(result.project.music!.volume, .35);
      expect(result.project.music!.trimStart, 2);
      expect(result.project.music!.trimEnd, 5);
      expect(result.project.scenes.single.voiceover!.trimStart, 1);
      expect(result.project.music!.name, 'music.wav');
    },
  );
  test('later formatting clears base styles and earlier run styles', () {
    final runs = resolveTextRuns('ABCDE', [
      const TextFormatRun(start: 1, length: 3, bold: true),
      const TextFormatRun(start: 2, length: 1, italic: true),
    ], underline: true);
    expect(runs.map((r) => r.length), [1, 1, 1, 1, 1]);
    expect(runs[0].underline, true);
    expect(runs[1].underline, false);
    expect(runs[2].bold, false);
    expect(runs[2].italic, true);
  });
  test('invalid runs cannot split a surrogate pair', () {
    final runs = resolveTextRuns('A😀B', [
      const TextFormatRun(start: 2, length: 1, bold: true),
    ]);
    expect(runs.any((r) => r.start == 2), false);
  });
  test('rich formatting changes vector contours and cache identity', () async {
    final art = ArtworkStore();
    addTearDown(art.dispose);
    final plain = Graphic(text: 'MMMM', fontSize: 32);
    final rich = plain.copyWith(
      formatRuns: [
        const TextFormatRun(start: 1, length: 2, bold: true, underline: true),
      ],
    );
    final a = await art.load(plain), b = await art.load(rich);
    expect(art.key(plain), isNot(art.key(rich)));
    expect(a.length, isNot(b.length));
    expect(identical(b, await art.load(rich)), true);
  });
  test(
    'built-in templates fill the board with editable promotional compositions',
    () async {
      final thinking = await BuiltInTemplates.load('Character Thinking');
      expect(thinking.graphics.length, 6);
      expect(
        thinking.graphics.any((g) => g.text?.contains('فكرة') == true),
        true,
      );
      expect(
        thinking.graphics.every(
          (g) => g.rect.right <= 960 && g.rect.bottom <= 540,
        ),
        true,
      );
      final caption = await BuiltInTemplates.load('Character with Caption');
      expect(caption.graphics.length, 5);
      expect(caption.graphics.first.height, greaterThan(300));
      expect(caption.graphics.where((g) => g.text != null).length, 3);
      final title = await BuiltInTemplates.load('Title Intro');
      expect(title.graphics.length, 5);
      expect(
        title.graphics.any((g) => g.text?.contains('motion') == true),
        true,
      );
      expect(
        title.graphics.any((g) => g.text?.contains('أفكارك') == true),
        true,
      );
      final speaking = await BuiltInTemplates.load('Character Speaking');
      expect(speaking.graphics.length, 6);
      expect(speaking.graphics.first.width, greaterThan(200));
      expect(speaking.graphics.every((g) => g.duration > 0), true);

      final asyncLesson = await BuiltInTemplates.load(
        BuiltInTemplates.dartAsyncGenerators,
      );
      expect(
        BuiltInTemplates.names,
        isNot(contains('Flutter Learning: Widgets to Pixels')),
      );
      expect(
        asyncLesson.voiceover?.name,
        'dart-async-generators-narration.m4a',
      );
      expect(
        base64Decode(asyncLesson.voiceover!.data).length,
        greaterThan(1000000),
      );
      expect(asyncLesson.cameras.length, 4);
      expect(
        asyncLesson.graphics.any((g) => g.text?.contains('async*') == true),
        true,
      );
      expect(
        asyncLesson.graphics.any((g) => g.text?.contains('Stream') == true),
        true,
      );
      expect(
        asyncLesson.graphics.singleWhere((g) => g.text == 'yield').color,
        isNot(0xffffffff),
      );
      expect(
        asyncLesson.graphics.every(
          (g) => g.rect.right <= 960 && g.rect.bottom <= 540,
        ),
        true,
      );
      final asyncWriting = await BuiltInTemplates.suggestedMusic(
        BuiltInTemplates.dartAsyncGenerators,
      );
      expect(asyncWriting?.drawingOnly, true);
      expect(asyncWriting?.name, 'writing_pencil.wav');
      expect(asyncWriting?.volume, .22);
      final existing = const AudioClip(name: 'my-song.mp3', data: 'existing');
      final project = DoodleProject(music: existing);
      expect(
        identical(
          BuiltInTemplates.applySuggestedMusic(project, asyncWriting).music,
          existing,
        ),
        true,
      );
      final emptyProject = DoodleProject();
      expect(
        BuiltInTemplates.applySuggestedMusic(emptyProject, asyncWriting).music,
        asyncWriting,
      );
      final legacyProject = DoodleProject(
        music: const AudioClip(
          name: 'writing_soft.wav',
          data: 'legacy-template-audio',
          volume: .14,
          drawingOnly: true,
        ),
      );
      expect(
        BuiltInTemplates.applySuggestedMusic(legacyProject, asyncWriting).music,
        asyncWriting,
      );
      expect(Graphic().x, 0);
      expect(Graphic().y, 0);
    },
  );
}
