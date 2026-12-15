import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/graphic_connections.dart';
import 'package:mbsketch/core/document/domain/connection_clearance.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/core/generation/contracts/studio_ai.dart';
import 'package:mbsketch/features/video_director/domain/production/director_illustrated_connections.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_document.dart';
import 'package:mbsketch/features/video_director/domain/director_unit_layout.dart';

import 'script_studio_test.dart' show FakeStudioAi;

class RelationAi extends FakeStudioAi implements VisualStudioAi {
  final relationshipReply = Completer<Map<String, dynamic>>();
  Map<String, dynamic>? supplied;
  @override
  Future<Map<String, dynamic>> generateVisual({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    required Uint8List image,
  }) {
    supplied = jsonDecode(prompt) as Map<String, dynamic>;
    return relationshipReply.future;
  }
}

void main() {
  final link = {
    'from': 'app',
    'to': 'package',
    'name': 'الحزمة المحلية',
    'evidence': 'التطبيق يستخدم الباكدج المحلية',
    'stroke': '#167798',
    'via': <String>[],
  };
  const narration = 'أثناء التطوير التطبيق يستخدم الباكدج المحلية مباشرة';
  test('indirect reachability uses every grounded intermediate step without a false shortcut', () {
    const spoken = 'App uses A directly. A uses B. App uses B through A.';
    final directA = {
      ...link,
      'from': 'app',
      'to': 'a',
      'evidence': 'App uses A directly.',
    };
    final directB = {...link, 'from': 'a', 'to': 'b', 'evidence': 'A uses B.'};
    final indirect = {
      ...link,
      'from': 'app',
      'to': 'b',
      'evidence': 'App uses B through A.',
      'via': ['a'],
    };
    final selected = parseIllustratedRelationships(
      {
        'links': [directA, directB, indirect],
      },
      {'app', 'a', 'b'},
      spoken,
      requireVia: true,
    );
    expect(selected.map((e) => (e.from, e.to)), [('app', 'a'), ('a', 'b')]);
    for (final bad in [
      {
        ...indirect,
        'via': ['missing'],
      },
      {
        ...indirect,
        'via': ['a', 'a'],
      },
      {
        ...indirect,
        'via': ['app'],
      },
      {...indirect, 'via': null},
    ]) {
      expect(
        () => parseIllustratedRelationships(
          {
            'links': [directA, directB, bad],
          },
          {'app', 'a', 'b'},
          spoken,
          requireVia: true,
        ),
        throwsFormatException,
      );
    }
    expect(
      () => parseIllustratedRelationships(
        {
          'links': [directA, indirect],
        },
        {'app', 'a', 'b'},
        spoken,
        requireVia: true,
      ),
      throwsFormatException,
    );
    // Previously saved/direct helper input remains compatible; live inference
    // must supply the explicit direct/mediated distinction.
    final old = {...directA}..remove('via');
    expect(
      parseIllustratedRelationships(
        {
          'links': [old],
        },
        {'app', 'a'},
        spoken,
      ),
      hasLength(1),
    );
    expect(
      () => parseIllustratedRelationships(
        {
          'links': [old],
        },
        {'app', 'a'},
        spoken,
        requireVia: true,
      ),
      throwsFormatException,
    );
  });
  test('relationships require real different endpoints, unique pairs and an exact narration excerpt', () {
    expect(
      parseIllustratedRelationships(
        {
          'links': [link],
        },
        {'app', 'package'},
        narration,
      ),
      hasLength(1),
    );
    for (final invalid in [
      {'links': null},
      {
        'links': [link, link],
      },
      {
        'links': [
          {...link, 'from': 'unknown'},
        ],
      },
      {
        'links': [
          {...link, 'to': 'app'},
        ],
      },
      {
        'links': [
          {...link, 'evidence': 'Invented meaning'},
        ],
      },
      {
        'links': [
          {...link, 'name': ''},
        ],
      },
      {
        'links': [
          {...link, 'stroke': 'url(private)'},
        ],
      },
    ]) {
      expect(
        () => parseIllustratedRelationships(invalid, {
          'app',
          'package',
        }, narration),
        throwsFormatException,
      );
    }
  });
  final scene = Scene(
    id: 'scene',
    holdDuration: 4,
    sourceJson: const {'OwnerMetadata': true},
    audioClips: const [
      SceneAudioClip(
        id: 'voice',
        clip: AudioClip(name: 'voice', data: 'original-bytes', volume: .7),
        start: 0,
        sourceDuration: 4,
      ),
    ],
    graphics: [
      Graphic(
        id: 'app',
        name: 'تطبيق',
        x: 80,
        y: 150,
        width: 110,
        height: 100,
        duration: 1,
      ),
      Graphic(
        id: 'package',
        name: 'باكدج',
        x: 700,
        y: 150,
        width: 120,
        height: 100,
        duration: 1,
      ),
    ],
  );
  final board = ReferenceBoard(
    title: 'محلي',
    prompt: 'Separated physical units only',
    narration: narration,
    image: base64Encode([1, 2, 3]),
  );
  test('staggered real teaching units route direct steps without changing source units or adding an indirect shortcut', () async {
    final fixture = jsonDecode(
      await File(
        'test/fixtures/director_connections/staggered_teaching_units.json',
      ).readAsString(),
    ) as Map;
    const canvas = Size(960, 540);
    final units = [
      for (final row in fixture['units'])
        Graphic(
          id: row['id'],
          name: row['id'],
          x: (row['bounds'][0] as num) * canvas.width,
          y: (row['bounds'][1] as num) * canvas.height,
          width: (row['bounds'][2] as num) * canvas.width,
          height: (row['bounds'][3] as num) * canvas.height,
          duration: 1,
        ),
    ];
    final original = scene.copyWith(graphics: units);
    final ai = RelationAi();
    final future = DirectorIllustratedConnections(ai).compose(
      board: ReferenceBoard(
        title: board.title,
        prompt: board.prompt,
        image: board.image,
        narration: 'App uses A directly. A uses B. App uses B through A.',
      ),
      scene: original,
      canvas: canvas,
      model: 'test',
      active: () => true,
    );
    ai.relationshipReply.complete({
      'links': [
        {...link, 'from': 'app', 'to': 'a', 'evidence': 'App uses A directly.'},
        {...link, 'from': 'a', 'to': 'b', 'evidence': 'A uses B.'},
        {
          ...link,
          'from': 'app',
          'to': 'b',
          'evidence': 'App uses B through A.',
          'via': ['a'],
        },
      ],
    });
    final connected = await future;
    expect(hasUnsafeClearanceConnection([connected]), false);
    expect(
      connected.graphics.take(units.length).map((g) => g.id),
      units.map((g) => g.id),
    );
    expect(
      connected.graphics.where((g) => g.sourceJson['FlutterConnection'] is Map),
      hasLength(2),
    );
    expect(
      connected.audioClips.map((c) => c.toJson()),
      original.audioClips.map((c) => c.toJson()),
    );
    for (final (i, g) in connected.graphics.take(units.length).indexed) {
      expect(g.svg, units[i].svg);
      expect(g.sourceJson, units[i].sourceJson);
      expect(
        (g.rect.center - units[i].rect.center).distance,
        closeTo(0, .000001),
      );
      expect(
        g.width,
        greaterThanOrEqualTo(units[i].width * directorMinimumUnitScale),
      );
    }
  });
  test('native composition preserves every original element and audio, attaches both dependencies, and remaps real IDs on a board visit', () async {
    final ai = RelationAi();
    final future = DirectorIllustratedConnections(ai).compose(
      board: board,
      scene: scene,
      canvas: const Size(960, 540),
      model: 'test',
      active: () => true,
    );
    expect((ai.supplied!['units'] as List).map((u) => u['id']), [
      'app',
      'package',
    ]);
    ai.relationshipReply.complete({
      'links': [link],
    });
    final result = await future;
    expect(
      result.graphics.take(2).map((g) => g.toJson()),
      scene.graphics.map((g) => g.toJson()),
    );
    expect(
      result.audioClips.map((c) => c.toJson()),
      scene.audioClips.map((c) => c.toJson()),
    );
    expect(result.sourceJson, scene.sourceJson);
    expect(hasUnsafeClearanceConnection([result]), false);
    final arrow = result.graphics.last;
    final ids = {for (final g in result.graphics) g.id: 'visit-${g.id}'};
    final returned = result.copyWith(
      graphics: [
        for (final g in result.graphics)
          g.copyWith(
            id: ids[g.id],
            sourceJson: remapGraphicConnections(g, ids),
          ),
      ],
    );
    expect(returned.graphics.length, result.graphics.length);
    expect(hasUnsafeClearanceConnection([returned]), false);
    final connection =
        returned.graphics.last.sourceJson['FlutterConnection'] as Map;
    expect(
      [connection['from'], connection['to']],
      ['visit-app', 'visit-package'],
    );
    expect(
      arrow.sourceJson['FlutterDirectorRelationshipEvidence'],
      link['evidence'],
    );
    final dependencies = syncRevealDependencies(
      arrow,
      ElementSpeechLink(
        graphicId: arrow.id,
        firstWord: 0,
        lastWord: 1,
        confidence: 1,
        reason: 'actual phrase',
      ),
    );
    expect(dependencies, containsAll(['app', 'package']));
    final saved = DoodleProject(scenes: [returned]).encode();
    expect(DoodleProject.decode(saved).encode(), saved);
  });
  test('saved profile boards retain every unit and relationship with a bounded readable compact stroke', () async {
    final fixtures = jsonDecode(
      await File('test/fixtures/director_connections/saved_profile_boards.json')
          .readAsString(),
    ) as List;
    for (final fixture in fixtures) {
      final size = fixture['size'] as List;
      final canvas = Size(
        (size[0] as num).toDouble(),
        (size[1] as num).toDouble(),
      );
      final units = [
        for (final item in fixture['units'])
          Graphic(
            id: item['id'],
            name: item['id'],
            x: item['bounds'][0],
            y: item['bounds'][1],
            width: item['bounds'][2],
            height: item['bounds'][3],
            duration: 2,
            delay: .2,
            svg: '<svg/>',
            sourceJson: {'UnknownManualData': item['id']},
          ),
      ];
      final original = scene.copyWith(graphics: units);
      final before = jsonEncode(original.toJson());
      final ai = RelationAi();
      final future = DirectorIllustratedConnections(ai).compose(
        board: board,
        scene: original,
        canvas: canvas,
        model: 'test',
        active: () => true,
      );
      ai.relationshipReply.complete({
        'links': [
          for (final edge in fixture['links']) {...link, ...edge},
        ],
      });
      final result = await future;
      expect(jsonEncode(original.toJson()), before);
      expect(result.audioClips, original.audioClips);
      expect(result.cameras, original.cameras);
      expect(
        result.graphics.take(units.length).map((g) => g.id),
        units.map((g) => g.id),
      );
      for (final (index, unit) in units.indexed) {
        final actual = result.graphics[index];
        expect(
          (actual.rect.center - unit.rect.center).distance,
          closeTo(0, 1e-9),
        );
        expect(
          actual.width / unit.width,
          inInclusiveRange(directorMinimumUnitScale - 1e-12, 1),
        );
        expect(
          actual.height / unit.height,
          closeTo(actual.width / unit.width, 1e-12),
        );
        expect(actual.sourceJson, unit.sourceJson);
        expect(actual.svg, unit.svg);
        expect(actual.duration, unit.duration);
        expect(actual.delay, unit.delay);
      }
      final arrows = result.graphics.skip(units.length).toList();
      expect(arrows, hasLength((fixture['links'] as List).length));
      expect(hasUnsafeClearanceConnection([result]), false);
      final expectedStroke = fixture['name'] == 'package_map'
          ? directorConnectionCompactReviewStroke
          : directorConnectionReviewStroke;
      for (final (index, arrow) in arrows.indexed) {
        final connection = arrow.sourceJson['FlutterConnection'] as Map;
        expect(connection['from'], fixture['links'][index]['from']);
        expect(connection['to'], fixture['links'][index]['to']);
        expect(
          connection['strokeWidth'],
          canvas.width / directorConnectionReviewWidth * expectedStroke,
        );
        expect(
          connection['gap'],
          (connection['strokeWidth'] as num) * directorConnectionGapInStrokes,
        );
        expect(connection['routeValid'], true);
        expect(
          arrow.sourceJson['FlutterDirectorRelationshipEvidence'],
          link['evidence'],
        );
      }
      // Rebuilds and save/reopen resolve the same route; originals are immutable.
      final saved = jsonEncode(result.toJson());
      expect(jsonEncode(Scene.fromJson(jsonDecode(saved)).toJson()), saved);
      if (fixture['name'] == 'build_or_reuse') {
        expect(
          result.graphics.take(units.length).map((g) => g.toJson()).toList(),
          units.map((g) => g.toJson()).toList(),
        );
        expect(result.sourceJson, original.sourceJson);
      }
    }
  });
  test('dense shared-dependency layout fails explicitly without dropping a relation or changing the source', () async {
    final fixture = jsonDecode(
      await File(
        'test/fixtures/director_connections/dense_shared_dependency.json',
      ).readAsString(),
    ) as Map;
    final size = fixture['size'] as List;
    final canvas = Size(
      (size[0] as num).toDouble(),
      (size[1] as num).toDouble(),
    );
    final units = [
      for (final item in fixture['units'])
        Graphic(
          id: item['id'],
          name: item['id'],
          x: (item['bounds'][0] as num).toDouble(),
          y: (item['bounds'][1] as num).toDouble(),
          width: (item['bounds'][2] as num).toDouble(),
          height: (item['bounds'][3] as num).toDouble(),
        ),
    ];
    final ai = RelationAi();
    const spoken = 'A real grounded relationship.';
    final future = DirectorIllustratedConnections(ai).compose(
      board: ReferenceBoard(
        title: 'Shared dependencies',
        prompt: 'Five directed dependencies',
        image: board.image,
        narration: spoken,
      ),
      scene: scene.copyWith(graphics: units),
      canvas: canvas,
      model: 'test',
      active: () => true,
    );
    ai.relationshipReply.complete({
      'links': [
        for (final item in fixture['links'])
          {...link, 'from': item['from'], 'to': item['to'], 'evidence': spoken},
      ],
    });
    await expectLater(
      future,
      throwsA(isA<DirectorIllustratedLayoutRejected>()),
    );
    final width =
        canvas.width /
        directorConnectionReviewWidth *
        directorConnectionReviewStroke;
    final layout = spreadIllustratedUnits(units, gutter: width * 12);
    final byId = {for (final g in layout.graphics) g.id: g};
    for (final edge in fixture['links']) {
      expect(
        routeWithClearance(
          from: byId[edge['from']]!.rect,
          to: byId[edge['to']]!.rect,
          obstacles: layout.graphics.map((g) => g.rect).toList(),
          bounds: (Offset.zero & canvas).deflate(width * 4),
          clearance: width * 4,
          endpointRun: width * 4,
          fromPortsPerSide: maxClearancePortsPerSide,
          toPortsPerSide: maxClearancePortsPerSide,
          allowExtendedDetours: true,
        ),
        isNotNull,
      );
    }
    expect(units.map((g) => g.id).toSet(), hasLength(units.length));
    expect(scene.audioClips.first.clip.data, 'original-bytes');
  });
  test(
    'late relation proposals are rejected without altering the source scene',
    () async {
      final ai = RelationAi();
      var active = true;
      final before = jsonEncode(scene.toJson());
      final result = DirectorIllustratedConnections(ai).compose(
        board: board,
        scene: scene,
        canvas: const Size(960, 540),
        model: 'test',
        active: () => active,
      );
      active = false;
      ai.relationshipReply.complete({
        'links': [link],
      });
      await expectLater(result, throwsFormatException);
      expect(jsonEncode(scene.toJson()), before);
    },
  );
  test('cancellation after routing dispatch rejects the worker result without changing source', () async {
    final ai = RelationAi();
    var active = true;
    final before = jsonEncode(scene.toJson());
    final future = DirectorIllustratedConnections(ai).compose(
      board: board,
      scene: scene,
      canvas: const Size(960, 540),
      model: 'test',
      active: () => active,
    );
    ai.relationshipReply.complete({
      'links': [link],
    });
    // The continuation dispatches pure geometry first; cancel in the next
    // microtask, before a worker response can be published on the event queue.
    scheduleMicrotask(() => active = false);
    await expectLater(
      future,
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'cause',
          'stale_project',
        ),
      ),
    );
    expect(jsonEncode(scene.toJson()), before);
  });
  test('bounded spacing opens a real routed corridor without changing unit data, order, audio or semantic centres', () async {
    final tight = scene.copyWith(
      graphics: [
        scene.graphics[0].copyWith(
          x: 20,
          y: 20,
          width: 200,
          height: 260,
          svg: '<svg/>',
        ),
        scene.graphics[1].copyWith(
          x: 240,
          y: 20,
          width: 200,
          height: 260,
          svg: '<svg/>',
        ),
      ],
    );
    final before = jsonEncode(tight.toJson());
    final ai = RelationAi();
    final result = DirectorIllustratedConnections(ai).compose(
      board: board,
      scene: tight,
      canvas: const Size(480, 300),
      model: 'test',
      active: () => true,
    );
    ai.relationshipReply.complete({
      'links': [link],
    });
    final connected = await result;
    expect(hasUnsafeClearanceConnection([connected]), false);
    final layout = connected.sourceJson['FlutterDirectorUnitLayout'] as Map;
    expect(layout['scale'], inInclusiveRange(directorMinimumUnitScale, .999));
    expect(
      connected.graphics.take(2).map((g) => g.id),
      tight.graphics.map((g) => g.id),
    );
    for (var i = 0; i < 2; i++) {
      final old = tight.graphics[i], fresh = connected.graphics[i];
      expect(
        (fresh.rect.center - old.rect.center).distance,
        closeTo(0, .000001),
      );
      expect(fresh.svg, old.svg);
      expect(fresh.text, old.text);
      expect(fresh.sourceJson, old.sourceJson);
      expect(
        [fresh.duration, fresh.delay, fresh.groupId, fresh.rotation],
        [old.duration, old.delay, old.groupId, old.rotation],
      );
    }
    expect(
      connected.audioClips.map((c) => c.toJson()),
      tight.audioClips.map((c) => c.toJson()),
    );
    expect(jsonEncode(tight.toJson()), before);
  });
  test('insufficient spacing at the minimum allowed scale still rejects the whole uncommitted composition', () async {
    final nested = scene.copyWith(
      graphics: [
        scene.graphics[0].copyWith(x: 10, y: 10, width: 450, height: 280),
        scene.graphics[1].copyWith(x: 20, y: 20, width: 430, height: 260),
      ],
    );
    final before = jsonEncode(nested.toJson());
    final ai = RelationAi();
    final result = DirectorIllustratedConnections(ai).compose(
      board: board,
      scene: nested,
      canvas: const Size(480, 300),
      model: 'test',
      active: () => true,
    );
    ai.relationshipReply.complete({
      'links': [link],
    });
    await expectLater(result, throwsFormatException);
    expect(jsonEncode(nested.toJson()), before);
    final layout = spreadIllustratedUnits(nested.graphics, gutter: 100);
    expect(layout.scale, directorMinimumUnitScale);
  });
  test('native editable technical boards keep their existing relationships without another inference call', () async {
    final ai = RelationAi();
    expect(
      await DirectorIllustratedConnections(ai).compose(
        board: board.copyWith(editableScene: scene),
        scene: scene,
        canvas: const Size(960, 540),
        model: 'test',
        active: () => true,
      ),
      same(scene),
    );
    expect(ai.supplied, isNull);
  });
}
