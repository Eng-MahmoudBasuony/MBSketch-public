import 'dart:ui';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/drawing/domain/drawing_geometry.dart';
import 'package:mbsketch/features/drawing/domain/editable_drawing.dart';
import 'package:mbsketch/features/drawing/domain/drawing_stroke.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_document.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_scheduler.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_composition.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_link_refinement.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_emphasis.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_clearance.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_emphasis_options.dart';
import 'package:mbsketch/features/scene_sync/data/sync_clearance_builder.dart';
import 'package:mbsketch/features/scene_sync/data/scene_linker.dart';
import 'package:mbsketch/features/scene_sync/data/whisper_result.dart';
import 'package:mbsketch/features/scene_sync/application/sync_draft_preparation.dart';

SpeechTranscript speech() => SpeechTranscript(
  words: [
    for (var i = 0; i < 20; i++)
      SpeechWord('word $i', i.toDouble(), i + .8, .95),
  ],
  engine: 'native',
  fingerprint: 'audio',
);
ElementSpeechLink link(
  String id,
  int first,
  int last, {
  SyncEmphasis emphasis = SyncEmphasis.none,
  int? mark,
  List<String> dependencies = const [],
}) => ElementSpeechLink(
  graphicId: id,
  firstWord: first,
  lastWord: last,
  confidence: .9,
  reason: 'meaning',
  emphasis: emphasis,
  emphasisWord: mark,
  dependencies: dependencies,
);
const svg =
    '<svg width="100" height="50" xmlns="http://www.w3.org/2000/svg"><path d="M10 10 L90 40" fill="none" stroke="black"/></svg>';
SyncSchedule run(
  Scene scene,
  List<ElementSpeechLink> links, {
  List<SyncCue> previous = const [],
  Set<String>? part,
  bool semantic = false,
}) => const WhiteboardSyncPolicy().schedule(
  scene: scene,
  transcript: speech(),
  links: links,
  drawingCosts: {for (final g in scene.graphics) g.id: 2},
  previous: previous,
  resyncIds: part,
  semanticOrder: semantic,
);

void main() {
  test('geometry review cannot rewrite reveals, spoken beats or accepted teaching points', () {
    const original = ElementSpeechLink(
      graphicId: 'a',
      firstWord: 0,
      lastWord: 4,
      confidence: .8,
      reason: 'original',
      emphasis: SyncEmphasis.underline,
      emphasisWord: 3,
      region: [.1, .1, .4, .3],
      additionalEmphases: [
        SpeechEmphasis(
          kind: SyncEmphasis.underline,
          word: 12,
          reason: 'address',
          region: [.1, .4, .9, .6],
        ),
        SpeechEmphasis(
          kind: SyncEmphasis.ring,
          word: 16,
          reason: 'version',
          region: [.1, .7, .5, .9],
        ),
      ],
    );
    const reviewed = ElementSpeechLink(
      graphicId: 'a',
      firstWord: 19,
      lastWord: 19,
      confidence: 1,
      reason: 'changed',
      emphasis: SyncEmphasis.none,
      emphasisWord: 19,
      region: [0, 0, 1, 1],
      additionalEmphases: [
        SpeechEmphasis(
          kind: SyncEmphasis.pointer,
          word: 19,
          reason: 'address pointer',
          region: [.1, .4, .8, .6],
        ),
        SpeechEmphasis(
          kind: SyncEmphasis.corners,
          word: 19,
          reason: 'changed version',
          region: [0, 0, 1, 1],
        ),
      ],
    );
    final result = refinePenLinks([original], [reviewed], {
      'sync-emphasis:a:1',
    }).single;
    expect(result.firstWord, 0);
    expect(result.lastWord, 4);
    expect(result.confidence, .8);
    expect(result.emphasis, SyncEmphasis.underline);
    expect(result.emphasisWord, 3);
    expect(result.additionalEmphases.first.kind, SyncEmphasis.pointer);
    expect(result.additionalEmphases.first.word, 12);
    expect(
      result.additionalEmphases.last,
      same(original.additionalEmphases.last),
    );
    expect(
      () => refinePenLinks([original], [], {'sync-emphasis:a'}),
      throwsFormatException,
    );
  });

  test('pale annotation surfaces retain gray and white glyphs and protect neighboring fills', () {
    Uint8List canvas(int red, int green, int blue) {
      final pixels = Uint8List(32 * 32 * 4);
      for (var i = 0; i < 32 * 32; i++) {
        pixels[i * 4] = red;
        pixels[i * 4 + 1] = green;
        pixels[i * 4 + 2] = blue;
        pixels[i * 4 + 3] = 255;
      }
      return pixels;
    }

    final pale = canvas(170, 225, 240);
    for (var y = 10; y < 20; y++) {
      for (var x = 12; x < 15; x++) {
        final i = (y * 32 + x) * 4;
        pale[i] = pale[i + 1] = pale[i + 2] = 220;
      }
    }
    final mask = prepareSyncInkCoverage((
      rgba: pale,
      width: 32,
      height: 32,
      background: null,
    ));
    expect(mask.alpha[5 * 32 + 5], 255);
    expect(mask.detailAlpha![5 * 32 + 5], 0);
    expect(mask.detailAlpha![15 * 32 + 13], 255);
    final dark = canvas(0, 0, 0);
    for (var y = 10; y < 20; y++) {
      for (var x = 12; x < 15; x++) {
        final i = (y * 32 + x) * 4;
        dark[i] = dark[i + 1] = dark[i + 2] = 255;
      }
    }
    final whiteText = prepareSyncInkCoverage((
      rgba: dark,
      width: 32,
      height: 32,
      background: null,
    ), surfaceBackground: 0xff000000);
    expect(whiteText.detailAlpha![15 * 32 + 13], 255);
  });
  test('a short native pointer stops outside the protected term and retains editable arrow geometry', () {
    final target = Graphic(
      id: 'term',
      svg: svg,
      x: 100,
      y: 100,
      width: 100,
      height: 50,
    );
    const cue = SyncCue(
      id: 'sync-emphasis:term',
      graphicId: 'term',
      start: 5,
      duration: .65,
      firstWord: 5,
      lastWord: 5,
      emphasis: SyncEmphasis.pointer,
    );
    final pointer = const SyncEmphasisGeometry().generate(
      target: target,
      cue: cue,
      neighbors: [target],
      canvas: const Size(500, 500),
      background: 0xffffffff,
    );
    expect(pointer, isNotNull);
    final stroke = EditableDrawing.of(pointer!)!.stroke;
    expect(stroke.tool, DrawingTool.arrow);
    expect(stroke.points.first.dx, greaterThan(stroke.points.last.dx));
    expect(stroke.points.last.dx, greaterThan(target.rect.right));
    expect(pointer.sourceJson.containsKey('FlutterConnection'), false);
  });
  test('disabled pinned teaching points retain their choice without occupying the pen lane', () {
    final scene = Scene(
      graphics: [Graphic(id: 'card', svg: svg)],
    );
    final links = [
      ElementSpeechLink(
        graphicId: 'card',
        firstWord: 0,
        lastWord: 2,
        confidence: 1,
        reason: 'card',
        additionalEmphases: [
          const SpeechEmphasis(
            kind: SyncEmphasis.underline,
            word: 12,
            reason: 'first',
            region: [0, 0, .4, .4],
          ),
          const SpeechEmphasis(
            kind: SyncEmphasis.underline,
            word: 12,
            reason: 'second',
            region: [.5, .5, 1, 1],
          ),
        ],
      ),
    ];
    final schedule = run(
      scene,
      links,
      previous: [
        const SyncCue(
          id: 'sync-emphasis:card:1',
          graphicId: 'card',
          start: 12,
          duration: .65,
          firstWord: 12,
          lastWord: 12,
          emphasis: SyncEmphasis.none,
          pinEmphasis: true,
        ),
      ],
    );
    expect(schedule.valid, true);
    expect(
      schedule.cues.firstWhere((c) => c.id == 'sync-emphasis:card:1').emphasis,
      SyncEmphasis.none,
    );
    expect(
      schedule.cues.firstWhere((c) => c.id == 'sync-emphasis:card:2').start,
      12,
    );
    final bad = links.single.toJson()..['additionalEmphases'] = null;
    expect(
      () => parseSceneLinks(
        {
          'links': [bad],
        },
        {'card'},
        20,
      ),
      throwsFormatException,
    );
  });

  test('distinct teaching points in one card retain separate beats, pins and partial resynchronization', () {
    final card = Graphic(
      id: 'card',
      svg: svg,
      x: 100,
      y: 100,
      width: 400,
      height: 250,
    );
    final other = Graphic(
      id: 'other',
      svg: svg,
      x: 600,
      y: 100,
      width: 100,
      height: 50,
    );
    final scene = Scene(graphics: [card, other]);
    final links = [
      ElementSpeechLink(
        graphicId: 'card',
        firstWord: 0,
        lastWord: 2,
        confidence: .9,
        reason: 'keyword',
        emphasis: SyncEmphasis.underline,
        emphasisWord: 3,
        region: [.1, .1, .5, .2],
        additionalEmphases: [
          const SpeechEmphasis(
            kind: SyncEmphasis.underline,
            word: 12,
            reason: 'address',
            region: [.1, .35, .9, .45],
          ),
          const SpeechEmphasis(
            kind: SyncEmphasis.underline,
            word: 16,
            reason: 'version',
            region: [.1, .65, .5, .75],
          ),
        ],
      ),
      link('other', 5, 8),
    ];
    final schedule = run(scene, links);
    expect(schedule.valid, true);
    expect(schedule.cues.map((c) => c.id), [
      'card',
      'sync-emphasis:card',
      'other',
      'sync-emphasis:card:1',
      'sync-emphasis:card:2',
    ]);
    final alpha = Uint8List(400 * 250);
    for (final (top, bottom) in [(25, 45), (88, 105), (163, 180)]) {
      for (var y = top; y < bottom; y++) {
        for (var x = 40; x < 190; x++) {
          alpha[y * 400 + x] = 255;
        }
      }
    }
    final prepared = prepareSyncGeometry(
      scene,
      const ProjectSettings(),
      links,
      schedule,
      inkClearance: SyncInkClearance({'card': SyncInkMask(400, 250, alpha)}),
    );
    expect(prepared.schedule.valid, true);
    expect(prepared.graphics.length, 3);
    final composed = composeSyncedScene(
      source: scene,
      schedule: prepared.schedule,
      transcript: speech(),
      script: '',
      links: links,
      emphasisGraphics: prepared.graphics,
    );
    expect(validSyncCommit(scene, composed), true);
    final reopened = DoodleProject.decode(
      DoodleProject(scenes: [composed]).encode(),
    ).scenes.single;
    final cues = existingSyncCues(reopened)
        .map(
          (c) => c.id == 'sync-emphasis:card:1'
              ? c.copyWith(start: 12.1, pinStart: true, pinEmphasis: true)
              : c,
        )
        .toList();
    final partial = run(reopened, links, previous: cues, part: {'other'});
    expect(partial.valid, true);
    expect(
      partial.cues.firstWhere((c) => c.id == 'sync-emphasis:card:1').start,
      12.1,
    );
    expect(
      partial.cues.firstWhere((c) => c.id == 'sync-emphasis:card:1').region,
      [.1, .35, .9, .45],
    );
    // A changed AI result must retain a manual point even if absent in the new suggestion.
    final replacement = run(reopened, [
      link('card', 0, 2),
      link('other', 5, 8),
    ], previous: cues);
    expect(
      replacement.cues.any((c) => c.id == 'sync-emphasis:card:1' && c.pinStart),
      true,
    );
    final parsed = parseSceneLinks(
      {'links': links.map((l) => l.toJson()).toList()},
      {'card', 'other'},
      20,
    );
    expect(parsed.first.additionalEmphases.map((e) => e.reason), [
      'address',
      'version',
    ]);
  });
  test('one point never receives stacked accents, while distinct internal points coexist', () {
    final card = Graphic(
      id: 'card',
      svg: svg,
      x: 100,
      y: 100,
      width: 200,
      height: 200,
    );
    const first = SyncCue(
      id: 'sync-emphasis:card',
      graphicId: 'card',
      start: 3,
      duration: .65,
      firstWord: 3,
      lastWord: 3,
      emphasis: SyncEmphasis.underline,
      region: [.1, .1, .8, .3],
    );
    const duplicate = SyncCue(
      id: 'sync-emphasis:card:1',
      graphicId: 'card',
      start: 12,
      duration: .65,
      firstWord: 12,
      lastWord: 12,
      emphasis: SyncEmphasis.ring,
      region: [.1, .1, .8, .3],
    );
    final reveals = run(Scene(graphics: [card]), [link('card', 0, 2)]).cues;
    final coverage = SyncInkClearance({
      'card': SyncInkMask(200, 200, Uint8List(40000)),
    });
    final prepared = prepareSyncGeometry(
      Scene(graphics: [card]),
      const ProjectSettings(),
      [link('card', 0, 2)],
      SyncSchedule([...reveals, first, duplicate], []),
      inkClearance: coverage,
    );
    expect(prepared.schedule.valid, true);
    expect(prepared.graphics.length, 1);
    expect(prepared.schedule.cues.last.emphasis, SyncEmphasis.none);
    final pinned = prepareSyncGeometry(
      Scene(graphics: [card]),
      const ProjectSettings(),
      [link('card', 0, 2)],
      SyncSchedule([
        ...reveals,
        first,
        duplicate.copyWith(pinEmphasis: true),
      ], []),
      inkClearance: coverage,
    );
    expect(pinned.schedule.valid, false);
  });

  test('tight interior teaching underline reuses native line instead of sweeping across lower content', () {
    final target = Graphic(
      id: 'a',
      svg: svg,
      x: 100,
      y: 100,
      width: 200,
      height: 100,
    );
    final alpha = Uint8List(200 * 100);
    for (var y = 20; y < 50; y++) {
      for (var x = 40; x < 160; x++) {
        alpha[y * 200 + x] = 255;
      }
    }
    for (var y = 60; y < 100; y++) {
      for (var x = 0; x < 200; x++) {
        alpha[y * 200 + x] = 255;
      }
    }
    final scene = Scene(graphics: [target]);
    const cue = SyncCue(
      id: 'sync-emphasis:a',
      graphicId: 'a',
      start: 10,
      duration: .65,
      firstWord: 10,
      lastWord: 10,
      emphasis: SyncEmphasis.underline,
      region: [.2, .2, .8, .5],
    );
    final proposal = safeSyncAccent(
      scene,
      const ProjectSettings(),
      target,
      cue,
      SyncInkClearance({'a': SyncInkMask(200, 100, alpha)}),
    );
    expect(proposal, isNotNull);
    expect(proposal!.cue.emphasis, SyncEmphasis.underline);
    expect(DrawingGeometry.canEditStyle(proposal.graphic), true);
    expect(RegExp(r'd="M[^"]*L[^"]*"').hasMatch(proposal.graphic.svg!), true);
    expect(proposal.graphic.rect.bottom, lessThan(160));
  });

  test('white paper permits owned annotations while glyphs and neighboring fills remain protected', () {
    final rgba = Uint8List(20 * 20 * 4)..fillRange(0, 20 * 20 * 4, 255);
    for (var y = 5; y < 10; y++) {
      for (var x = 5; x < 15; x++) {
        final i = (y * 20 + x) * 4;
        rgba[i] = rgba[i + 1] = rgba[i + 2] = 0;
      }
    }
    final mask = prepareSyncInkCoverage((
      rgba: rgba,
      width: 20,
      height: 20,
      background: null,
    ));
    final graphic = Graphic(
      id: 'card',
      svg: svg,
      x: 0,
      y: 0,
      width: 100,
      height: 100,
    );
    expect(mask.intersects(graphic, const Offset(50, 75), 1), true);
    expect(
      mask.intersects(graphic, const Offset(50, 75), 1, internal: true),
      false,
    );
    expect(
      mask.intersects(graphic, const Offset(50, 35), 1, internal: true),
      true,
    );
  });

  test('internal teaching region requires prepared ink clearance and rejects lettering or white fills', () {
    final target = Graphic(
      id: 'a',
      svg: svg,
      x: 100,
      y: 100,
      width: 100,
      height: 100,
    );
    const cue = SyncCue(
      id: 'sync-emphasis:a',
      graphicId: 'a',
      start: 10,
      duration: .65,
      firstWord: 10,
      lastWord: 10,
      emphasis: SyncEmphasis.underline,
      region: [.2, .2, .8, .5],
    );
    Graphic? make(SyncInkClearance? coverage) =>
        const SyncEmphasisGeometry().generate(
          target: target,
          cue: cue,
          neighbors: [target],
          canvas: const Size(400, 400),
          background: 0xffffffff,
          inkClearance: coverage,
        );
    expect(make(null), isNull);
    final alpha = Uint8List(100 * 100);
    for (var y = 20; y < 50; y++) {
      for (var x = 20; x < 80; x++) {
        alpha[y * 100 + x] = 255;
      }
    }
    expect(
      make(SyncInkClearance({'a': SyncInkMask(100, 100, alpha)})),
      isNotNull,
    );
    // The intended stroke crosses an unrelated enclosed white card or glyph.
    for (var y = 52; y < 59; y++) {
      for (var x = 40; x < 60; x++) {
        alpha[y * 100 + x] = 255;
      }
    }
    expect(make(SyncInkClearance({'a': SyncInkMask(100, 100, alpha)})), isNull);
  });

  test('later educational accent uses quiet time without shifting intervening reveals', () {
    final scene = Scene(
      graphics: [
        Graphic(id: 'a', svg: svg, x: 100, y: 100, width: 100, height: 50),
        Graphic(id: 'b', svg: svg, x: 300, y: 100, width: 100, height: 50),
        Graphic(id: 'c', svg: svg, x: 100, y: 300, width: 100, height: 50),
      ],
    );
    final links = [
      link('a', 0, 3, emphasis: SyncEmphasis.underline, mark: 10),
      link('b', 4, 7),
      link('c', 15, 18),
    ];
    final proposed = run(scene, links, semantic: true);
    expect(proposed.valid, true);
    expect(proposed.cues.map((c) => c.id), ['a', 'b', 'sync-emphasis:a', 'c']);
    expect(proposed.cues[1].start, 3.75);
    expect(proposed.cues[2].start, 10);
    expect(proposed.cues[3].start, 14.75);
    final geometry = prepareSyncGeometry(
      scene,
      const ProjectSettings(),
      links,
      proposed,
    );
    expect(geometry.schedule.valid, true);
    final next = composeSyncedScene(
      source: scene,
      schedule: geometry.schedule,
      transcript: speech(),
      script: '',
      emphasisGraphics: geometry.graphics,
      links: links,
    );
    expect(validSyncCommit(scene, next), true);
    final saved = existingSyncCues(next);
    final again = run(next, links, previous: saved, part: {'c'});
    expect(again.valid, true);
    expect(again.cues.map((c) => c.id), proposed.cues.map((c) => c.id));
    expect(again.cues[2].start, 10);
    expect(again.cues[1].start, 3.75);
  });
  test(
    'later accent never squeezes an occupied pen lane or silently moves a pin',
    () {
      final scene = Scene(
        graphics: [
          Graphic(id: 'a', svg: svg),
          Graphic(id: 'b', svg: svg),
        ],
      );
      final links = [
        link('a', 0, 3, emphasis: SyncEmphasis.underline, mark: 4),
        link('b', 4, 8),
      ];
      final free = run(scene, links);
      expect(free.valid, true);
      expect(free.cues.where((c) => c.isEmphasis), isEmpty);
      expect(free.cues.last.start, 3.75);
      final pinned = run(
        scene,
        links,
        previous: [
          const SyncCue(
            id: 'sync-emphasis:a',
            graphicId: 'a',
            start: 4,
            duration: .65,
            firstWord: 4,
            lastWord: 4,
            emphasis: SyncEmphasis.underline,
            pinStart: true,
          ),
        ],
      );
      expect(pinned.valid, false);
      expect(
        pinned.issues.any((i) => i.blocking && i.cueId == 'sync-emphasis:a'),
        true,
      );
    },
  );

  test(
    'saved timing provenance never removes original artwork from clearance',
    () {
      final target = Graphic(
        id: 'a',
        x: 100,
        y: 100,
        width: 100,
        height: 50,
        svg: svg,
      );
      final neighbor = Graphic(
        id: 'b',
        x: 100,
        y: 152,
        width: 100,
        height: 20,
        svg: svg,
        sourceJson: {
          graphicSyncKey: {'version': syncFormatVersion, 'generated': false},
        },
      );
      const cue = SyncCue(
        id: 'sync-emphasis:a',
        graphicId: 'a',
        start: 4,
        duration: .65,
        firstWord: 4,
        lastWord: 4,
        emphasis: SyncEmphasis.underline,
      );
      final generated = const SyncEmphasisGeometry().generate(
        target: target,
        cue: cue,
        neighbors: [target, neighbor],
        canvas: const Size(400, 400),
        background: 0xffffffff,
      );
      expect(generated, isNull);
    },
  );
  test('semantic options and preparation share safe short underlines in a crowded layout', () {
    final target = Graphic(
      id: 'a',
      x: 100,
      y: 100,
      width: 100,
      height: 50,
      svg: svg,
    );
    final neighbor = Graphic(
      id: 'b',
      x: 90,
      y: 152,
      width: 20,
      height: 30,
      svg: svg,
    );
    final scene = Scene(graphics: [target, neighbor]);
    const cue = SyncCue(
      id: 'sync-emphasis:a',
      graphicId: 'a',
      start: 4,
      duration: .65,
      firstWord: 4,
      lastWord: 4,
      emphasis: SyncEmphasis.ring,
    );
    final options = safeSyncEmphasisOptions(
      scene,
      const ProjectSettings(),
      null,
    );
    expect(options[target.id], contains(SyncEmphasis.underline));
    final proposed = safeSyncAccent(
      scene,
      const ProjectSettings(),
      target,
      cue,
      null,
    );
    expect(proposed, isNotNull);
    expect(proposed!.cue.emphasis, SyncEmphasis.underline);
    expect(proposed.graphic.x, greaterThan(neighbor.rect.right));
    expect(proposed.graphic.y, greaterThan(target.rect.bottom));
  });
  test('reference padding clears only corner-connected board color and preserves enclosed white fills', () {
    final rgba = Uint8List(7 * 7 * 4)..fillRange(0, 7 * 7 * 4, 255);
    for (var y = 2; y <= 4; y++) {
      for (var x = 2; x <= 4; x++) {
        if (x == 3 && y == 3) continue;
        for (var c = 0; c < 3; c++) {
          rgba[(y * 7 + x) * 4 + c] = 0;
        }
      }
    }
    final mask = extractSyncAlpha((
      rgba: rgba,
      width: 7,
      height: 7,
      background: 0xffffffff,
    ));
    expect(mask[0], 0);
    expect(mask[3 * 7 + 3], 255);
    expect(mask[2 * 7 + 2], 255);
    final native = extractSyncAlpha((
      rgba: rgba,
      width: 7,
      height: 7,
      background: null,
    ));
    expect(native.every((v) => v == 255), true);
    final blank = Uint8List(7 * 7 * 4)..fillRange(0, 7 * 7 * 4, 255);
    expect(
      extractSyncAlpha((
        rgba: blank,
        width: 7,
        height: 7,
        background: 0xffffffff,
      )).every((v) => v == 255),
      true,
    );
  });
  test('coverage allows transparent neighbor space and protects intentional white fills', () {
    final target = Graphic(
      id: 'a',
      x: 100,
      y: 100,
      width: 100,
      height: 50,
      svg: svg,
    );
    final neighbor = Graphic(
      id: 'b',
      x: 100,
      y: 152,
      width: 100,
      height: 20,
      svg: svg,
    );
    const cue = SyncCue(
      id: 'sync-emphasis:a',
      graphicId: 'a',
      start: 4,
      duration: .65,
      firstWord: 4,
      lastWord: 4,
      emphasis: SyncEmphasis.underline,
    );
    Graphic? generate(SyncInkClearance? coverage) =>
        const SyncEmphasisGeometry().generate(
          target: target,
          cue: cue,
          neighbors: [target, neighbor],
          canvas: const Size(400, 400),
          background: 0xffffffff,
          inkClearance: coverage,
        );
    expect(generate(null), isNull);
    expect(
      generate(SyncInkClearance({'b': SyncInkMask(100, 20, Uint8List(2000))})),
      isNotNull,
    );
    final whiteFill = Uint8List(2000)..fillRange(0, 2000, 255);
    expect(
      generate(SyncInkClearance({'b': SyncInkMask(100, 20, whiteFill)})),
      isNull,
    );
    expect(generate(SyncInkClearance({})), isNull);
  });
  test(
    'free reveals lead speech and draw briskly, while fixed timing survives',
    () {
      final scene = Scene(
        graphics: [
          Graphic(id: 'a'),
          Graphic(id: 'b'),
        ],
      );
      final result = run(scene, [link('a', 0, 5), link('b', 10, 15)]);
      expect(result.cues.first.start, 0);
      expect(result.cues.first.duration, closeTo(1.4, .0001));
      expect(result.cues.last.start, 9.75);
      final fixed = result.cues
          .map((c) => c.copyWith(pinStart: true, pinDuration: true))
          .toList();
      final next = run(scene, [
        link('a', 1, 5),
        link('b', 11, 16),
      ], previous: fixed);
      expect(
        next.cues.map((c) => [c.start, c.duration]),
        fixed.map((c) => [c.start, c.duration]),
      );
    },
  );
  test('unsafe free ellipse adapts to native corners but pinned ellipse is preserved for review', () {
    final target = Graphic(
      id: 'a',
      x: 30,
      y: 30,
      width: 100,
      height: 50,
      svg: svg,
    );
    final neighbor = Graphic(
      id: 'b',
      x: 150,
      y: 30,
      width: 25,
      height: 50,
      svg: svg,
    );
    final scene = Scene(graphics: [target, neighbor]);
    const reveal = SyncCue(
      id: 'a',
      graphicId: 'a',
      start: 0,
      duration: 1,
      firstWord: 0,
      lastWord: 3,
    );
    const mark = SyncCue(
      id: 'sync-emphasis:a',
      graphicId: 'a',
      start: 2,
      duration: .65,
      firstWord: 2,
      lastWord: 2,
      emphasis: SyncEmphasis.ring,
    );
    final ready = prepareSyncGeometry(
      scene,
      const ProjectSettings(),
      [],
      SyncSchedule([reveal, mark], const []),
    );
    expect(ready.schedule.valid, true);
    expect(ready.schedule.cues.last.emphasis, SyncEmphasis.corners);
    expect(
      ready.graphics[mark.id]!.svg,
      contains('data-mbsketch-reveal="centerline"'),
    );
    final pinned = prepareSyncGeometry(
      scene,
      const ProjectSettings(),
      [],
      SyncSchedule([reveal, mark.copyWith(pinEmphasis: true)], const []),
    );
    expect(pinned.schedule.valid, false);
    expect(pinned.schedule.cues.last.emphasis, SyncEmphasis.ring);
  });
  test('partial resync follows current committed order after manual layer reordering', () {
    final source = Scene(
      graphics: [
        Graphic(id: 'b', duration: 1),
        Graphic(id: 'a', duration: 1),
      ],
      sourceJson: {
        sceneSyncKey: {
          'version': syncFormatVersion,
          'cues': [
            const SyncCue(
              id: 'a',
              graphicId: 'a',
              start: 0,
              duration: 1,
              firstWord: 0,
              lastWord: 5,
            ).toJson(),
            const SyncCue(
              id: 'b',
              graphicId: 'b',
              start: 6,
              duration: 1,
              firstWord: 6,
              lastWord: 11,
            ).toJson(),
          ],
        },
      },
    );
    final previous = existingSyncCues(source);
    expect(previous.map((c) => c.id), ['b', 'a']);
    final result = run(
      source,
      [link('a', 10, 15), link('b', 0, 5)],
      previous: previous,
      part: {'a'},
    );
    expect(result.valid, true);
    expect(result.cues.map((c) => c.id), ['b', 'a']);
    expect(result.cues.first.start, 0);
    expect(result.cues.first.duration, 1);
  });
  test(
    'locked generated accents cannot be moved, disabled or restyled by a draft',
    () {
      final target = Graphic(id: 'a', svg: svg, x: 100, y: 100, duration: 2);
      const markCue = SyncCue(
        id: 'sync-emphasis:a',
        graphicId: 'a',
        start: 2,
        duration: .65,
        firstWord: 2,
        lastWord: 2,
        emphasis: SyncEmphasis.underline,
      );
      final mark = const SyncEmphasisGeometry().generate(
        target: target,
        cue: markCue,
        neighbors: [target],
        canvas: const Size(960, 540),
        background: 0xffffffff,
      )!;
      final locked = pinEditedSyncTiming(mark, mark.copyWith(locked: true));
      final source = Scene(graphics: [target, locked]);
      const reveal = SyncCue(
        id: 'a',
        graphicId: 'a',
        start: 0,
        duration: 2,
        firstWord: 0,
        lastWord: 2,
      );
      final valid = SyncSchedule([reveal, markCue], const []);
      expect(
        prepareSyncGeometry(source, const ProjectSettings(), [
          link('a', 0, 2),
        ], valid).schedule.valid,
        true,
      );
      for (final changed in [
        markCue.copyWith(start: 3),
        markCue.copyWith(emphasis: SyncEmphasis.none),
        markCue.copyWith(emphasis: SyncEmphasis.corners),
      ]) {
        final draft = SyncSchedule([reveal, changed], const []);
        expect(
          prepareSyncGeometry(source, const ProjectSettings(), [
            link('a', 0, 2),
          ], draft).schedule.valid,
          false,
        );
        final composed = composeSyncedScene(
          source: source,
          schedule: draft,
          transcript: speech(),
          script: '',
          emphasisGraphics: {locked.id: locked},
        );
        expect(validSyncCommit(source, composed), false);
      }
    },
  );
  test(
    'deleted accents remain disabled and manual geometry remains pinned',
    () {
      const cue = SyncCue(
        id: 'sync-emphasis:a',
        graphicId: 'a',
        start: 2,
        duration: .65,
        firstWord: 2,
        lastWord: 2,
        emphasis: SyncEmphasis.ring,
      );
      final mark = Graphic(
        id: cue.id,
        svg: svg,
        sourceJson: {
          graphicSyncKey: {'generated': true, 'cue': cue.toJson()},
        },
      );
      final edited = pinEditedSyncTiming(mark, mark.copyWith(x: 50));
      expect(
        (edited.sourceJson[graphicSyncKey] as Map)['manualOverride'],
        true,
      );
      expect(
        SyncCue.fromJson(
          Map<String, dynamic>.from(
            (edited.sourceJson[graphicSyncKey] as Map)['cue'],
          ),
        ).pinEmphasis,
        true,
      );
      final deleted = Scene(
        graphics: [Graphic(id: 'a')],
        sourceJson: {
          sceneSyncKey: {
            'version': syncFormatVersion,
            'cues': [cue.toJson()],
          },
        },
      );
      expect(existingSyncCues(deleted).single.emphasis, SyncEmphasis.none);
      expect(existingSyncCues(deleted).single.pinEmphasis, true);
      final locked = pinEditedSyncTiming(mark, mark.copyWith(locked: true));
      final lockedCue = SyncCue.fromJson(
        Map<String, dynamic>.from(
          (locked.sourceJson[graphicSyncKey] as Map)['cue'],
        ),
      );
      expect(
        lockedCue.pinStart && lockedCue.pinDuration && lockedCue.pinEmphasis,
        true,
      );
      final hidden = pinEditedSyncTiming(mark, mark.copyWith(visible: false));
      final source = deleted.copyWith(
        graphics: [
          Graphic(id: 'a', svg: svg),
          hidden,
        ],
      );
      final restored = existingSyncCues(source).single;
      expect(restored.emphasis, SyncEmphasis.none);
      final schedule = run(source, [link('a', 1, 5)], previous: [restored]);
      final next = composeSyncedScene(
        source: source,
        schedule: schedule,
        transcript: speech(),
        script: '',
        emphasisGraphics: {},
      );
      expect(next.graphics.map((g) => g.id), ['a', hidden.id]);
      expect(next.graphics.last, same(hidden));
      expect(validSyncCommit(source, next), true);
    },
  );
  test(
    'speech vocabulary is stable after reorder and ignores generated marks',
    () {
      final a = Graphic(id: 'a', name: 'alpha');
      final b = Graphic(id: 'b', name: 'beta');
      final mark = Graphic(
        id: 'mark',
        name: 'accent',
        sourceJson: {
          graphicSyncKey: {'generated': true},
        },
      );
      expect(
        speechVocabulary(Scene(graphics: [a, b]), 'http'),
        speechVocabulary(Scene(graphics: [b, mark, a]), 'http'),
      );
    },
  );
  test(
    'scheduling preserves the scene end instead of adding its old hold twice',
    () {
      final source = Scene(
        graphics: [Graphic(id: 'a', duration: 2)],
        holdDuration: 18,
      );
      final schedule = run(source, [link('a', 10, 15)]);
      final next = composeSyncedScene(
        source: source,
        schedule: schedule,
        transcript: speech(),
        script: '',
        emphasisGraphics: {},
      );
      expect(
        next.graphics.single.delay +
            next.graphics.single.duration +
            next.holdDuration,
        20,
      );
    },
  );
  test('appearance begins with mention and completes during explanation with visual quiet', () {
    final scene = Scene(
      graphics: [
        Graphic(id: 'a'),
        Graphic(id: 'b'),
      ],
    );
    final result = run(scene, [link('a', 1, 5), link('b', 10, 15)]);
    expect(result.valid, true);
    expect(result.cues.first.start, .75);
    expect(result.cues.first.end, closeTo(2.15, .0001));
    expect(result.cues.last.start, 9.75);
  });
  test(
    'single pen schedule reserves emphasis and preserves next spoken window',
    () {
      final result = run(
        Scene(
          graphics: [
            Graphic(id: 'a'),
            Graphic(id: 'b'),
          ],
        ),
        [
          link('a', 1, 6, emphasis: SyncEmphasis.underline, mark: 4),
          link('b', 5, 10),
        ],
      );
      expect(result.valid, true);
      expect(result.cues.length, 3);
      expect(result.cues[1].start, greaterThanOrEqualTo(result.cues[0].end));
      expect(result.cues[1].end, lessThanOrEqualTo(result.cues[2].start));
      expect(result.cues[2].start, 4.75);
    },
  );
  test('tight window proposes instant reveal and omits optional mark without cumulative drift', () {
    final result = run(
      Scene(
        graphics: [
          Graphic(id: 'a'),
          Graphic(id: 'b'),
        ],
      ),
      [link('a', 1, 1, emphasis: SyncEmphasis.ring, mark: 1), link('b', 1, 8)],
    );
    expect(result.valid, true);
    expect(result.cues.where((c) => !c.isEmphasis).last.start, .75);
    expect(result.cues.where((c) => c.isEmphasis), isEmpty);
  });
  test('explicit and inferred connector dependencies are checked, semantic order resolves them', () {
    final scene = Scene(
      graphics: [
        Graphic(id: 'arrow'),
        Graphic(id: 'a'),
        Graphic(id: 'b'),
      ],
    );
    final links = [
      link('arrow', 8, 12, dependencies: ['a', 'b']),
      link('a', 1, 5),
      link('b', 5, 8),
    ];
    expect(run(scene, links).valid, false);
    final fixed = run(scene, links, semantic: true);
    expect(fixed.valid, true);
    expect(fixed.cues.map((c) => c.id), ['a', 'b', 'arrow']);
  });
  test(
    'groups preserve members once and source order; cycles cannot be forced',
    () {
      final scene = Scene(
        graphics: [
          Graphic(id: 'a', groupId: 'g'),
          Graphic(id: 'b', groupId: 'g'),
          Graphic(id: 'c'),
        ],
      );
      final r = run(scene, [
        link('a', 4, 8),
        link('b', 4, 10),
        link('c', 0, 3),
      ], semantic: true);
      expect(r.cues.map((c) => c.id), ['c', 'a', 'b']);
      final cycle = run(
        Scene(
          graphics: [
            Graphic(id: 'a'),
            Graphic(id: 'b'),
          ],
        ),
        [
          link('a', 0, 9, dependencies: ['b']),
          link('b', 1, 10, dependencies: ['a']),
        ],
        semantic: true,
      );
      expect(cycle.valid, false);
    },
  );
  test('partial resync preserves exact external timings, emphasis choice and manual pins', () {
    final scene = Scene(
      graphics: [
        Graphic(id: 'a'),
        Graphic(id: 'b'),
        Graphic(id: 'c'),
      ],
    );
    final links = [link('a', 0, 4), link('b', 5, 9), link('c', 12, 18)];
    final initial = run(scene, links);
    final pinned = [
      initial.cues[0],
      initial.cues[1].copyWith(
        start: 6,
        duration: 1,
        pinStart: true,
        pinDuration: true,
      ),
      initial.cues[2],
    ];
    final next = run(scene, links, previous: pinned, part: {'b'});
    expect(next.valid, true);
    expect(
      next.cues.map((c) => [c.start, c.duration]),
      pinned.map((c) => [c.start, c.duration]),
    );
  });
  test(
    'pin conflicts remain explicit instead of shifting external anchors',
    () {
      final scene = Scene(
        graphics: [
          Graphic(id: 'a'),
          Graphic(id: 'b'),
        ],
      );
      final initial = run(scene, [link('a', 0, 4), link('b', 5, 9)]);
      final pinned = [
        initial.cues[0].copyWith(duration: 7, pinDuration: true),
        initial.cues[1].copyWith(pinStart: true),
      ];
      final next = run(scene, [
        link('a', 0, 8),
        link('b', 5, 9),
      ], previous: pinned);
      expect(next.valid, false);
      expect(next.cues.last.start, 4.75);
    },
  );
  test('hidden elements keep slots and assets, cameras/audio/manual colors survive roundtrip', () {
    final hidden = Graphic(
      id: 'hidden',
      visible: false,
      svg: svg,
      color: 0xffff0000,
      duration: 8,
    );
    final scene = Scene(
      id: 's',
      graphics: [
        Graphic(id: 'a', svg: svg),
        hidden,
        Graphic(id: 'b', svg: svg),
      ],
      cameras: [CameraMove(start: 0, end: 9)],
      sourceJson: {'custom': 'preserve'},
    );
    final result = run(scene, [link('a', 1, 5), link('b', 10, 15)]);
    final composed = composeSyncedScene(
      source: scene,
      schedule: result,
      transcript: speech(),
      script: 'approved',
      emphasisGraphics: {},
    );
    expect(composed.graphics.map((g) => g.id), ['a', 'hidden', 'b']);
    expect(identical(composed.graphics[1], hidden), true);
    expect(composed.cameras, scene.cameras);
    expect(composed.sourceJson['custom'], 'preserve');
    final reopened = Scene.fromJson(composed.toJson());
    expect(
      existingSyncCues(reopened).map((c) => c.toJson()),
      result.cues.map((c) => c.toJson()),
    );
    final edited = pinEditedSyncTiming(
      reopened.graphics[0],
      reopened.graphics[0].copyWith(duration: 3),
    );
    final editedScene = reopened.copyWith(
      graphics: [edited, ...reopened.graphics.skip(1)],
    );
    expect(existingSyncCues(editedScene).first.pinDuration, true);
  });
  test('geometry is content relative, blue and rejects neighbors, rotation and edge collisions', () {
    final target = Graphic(
      id: 'a',
      x: 100,
      y: 100,
      width: 100,
      height: 50,
      svg: svg,
    );
    const cue = SyncCue(
      id: 'sync-emphasis:a',
      graphicId: 'a',
      start: 4,
      duration: .65,
      firstWord: 4,
      lastWord: 4,
      emphasis: SyncEmphasis.underline,
    );
    final g = const SyncEmphasisGeometry().generate(
      target: target,
      cue: cue,
      neighbors: [target],
      canvas: const Size(400, 400),
      background: 0xffffffff,
    );
    expect(g, isNotNull);
    expect(g!.svg, contains('#1565c0'));
    expect(g.y, greaterThan(target.rect.bottom));
    for (final background in [
      BoardBackground.black,
      BoardBackground.blueprint,
      BoardBackground.chalk,
    ]) {
      final light = const SyncEmphasisGeometry().generate(
        target: target,
        cue: cue,
        neighbors: [target],
        canvas: const Size(400, 400),
        background: 0xffffffff,
        boardBackground: background,
      );
      expect(light!.svg, contains('#90caf9'));
    }
    expect(
      const SyncEmphasisGeometry().generate(
        target: target,
        cue: SyncCue.fromJson({
          ...cue.toJson(),
          'region': [.1, .1, .6, .6],
        }),
        neighbors: [target],
        canvas: const Size(400, 400),
        background: 0xffffffff,
      ),
      isNull,
    );
    final blocker = Graphic(id: 'block', x: 90, y: 150, width: 140, height: 30);
    expect(
      const SyncEmphasisGeometry().generate(
        target: target,
        cue: cue,
        neighbors: [target, blocker],
        canvas: const Size(400, 400),
        background: 0xffffffff,
      ),
      null,
    );
  });
  test('composition refuses lost originals, repeated IDs and overlapping pen times', () {
    final scene = Scene(
      graphics: [
        Graphic(id: 'a'),
        Graphic(id: 'b'),
      ],
    );
    expect(
      () => composeSyncedScene(
        source: scene,
        schedule: SyncSchedule([
          const SyncCue(
            id: 'a',
            graphicId: 'a',
            start: 0,
            duration: 1,
            firstWord: 0,
            lastWord: 1,
          ),
        ], []),
        transcript: speech(),
        script: '',
        emphasisGraphics: {},
      ),
      throwsFormatException,
    );
  });
  test('untrusted semantic output cannot introduce IDs, missing elements or invalid word ranges', () {
    final j = {
      'links': [
        {
          'graphicId': 'a',
          'firstWord': 0,
          'lastWord': 1,
          'confidence': .9,
          'reason': 'a',
          'dependencies': [],
          'emphasis': 'none',
          'emphasisWord': 0,
          'region': [0, 0, 1, 1],
        },
      ],
    };
    expect(parseSceneLinks(j, {'a'}, 3).single.graphicId, 'a');
    expect(() => parseSceneLinks(j, {'a', 'b'}, 3), throwsFormatException);
    expect(() => parseSceneLinks(j, {'x'}, 3), throwsFormatException);
  });
  test('native word evidence keeps unequal timing, clips offsets and uncertain phrases', () {
    final result = parseWhisperResult({
      'result': {
        'transcription': [
          {
            'text': 'أول',
            'offsets': {'from': 0, 'to': 250},
            'tokens': [
              {'text': 'أول', 'p': .9},
            ],
          },
          {
            'text': 'Hosted repository',
            'offsets': {'from': 500, 'to': 2100},
            'tokens': [
              {'text': 'Hosted', 'p': .8},
            ],
          },
          {
            'text': 'untimed',
            'offsets': {'from': 2100, 'to': 2100},
          },
        ],
      },
      'start': 10.0,
      'end': 12.0,
      'engine': 'native',
      'fingerprint': 'audio',
    });
    expect(result.words.length, 2);
    expect(result.words.first.start, 10);
    expect(result.words.first.end, 10.25);
    expect(result.words.last.end, 12);
    expect(result.words.last.confidence, 0);
  });
}
