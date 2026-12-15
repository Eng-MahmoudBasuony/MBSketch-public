import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/connection_clearance.dart';
import 'package:mbsketch/core/document/domain/graphic_connections.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/project_files/data/project_decode.dart';
import 'package:mbsketch/features/project_files/data/project_importer.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_document.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_composition.dart';

Graphic object(String id, Rect rect) => Graphic(
  id: id,
  name: id,
  x: rect.left,
  y: rect.top,
  width: rect.width,
  height: rect.height,
  duration: 1,
  svg:
      '<svg xmlns="http://www.w3.org/2000/svg" width="${rect.width}" height="${rect.height}"><rect width="${rect.width}" height="${rect.height}" fill="black"/></svg>',
  sourceJson: const {'Unrelated': 'retained'},
);

Graphic connector({
  double gap = 12,
  List<double> bounds = const [0, 0, 600, 400],
}) => Graphic(
  id: 'connection',
  name: 'Relation',
  duration: .5,
  sourceJson: {
    'FlutterConnection': {
      'from': 'from',
      'to': 'to',
      'arrow': true,
      'routing': clearanceConnectionRouting,
      'gap': gap,
      'strokeWidth': 3,
      'stroke': '#167798',
      'bounds': bounds,
    },
  },
);

List<Offset> pathPoints(Graphic graphic) {
  final data = RegExp(r'<path d="([^"]+)"').firstMatch(graphic.svg!)![1]!;
  return [
    for (final match in RegExp(r'[ML]([-\d.e+]+) ([-\d.e+]+)').allMatches(data))
      Offset(double.parse(match[1]!), double.parse(match[2]!)),
  ];
}

void checkArrow(Graphic graphic, List<Rect> objects, Rect target, Rect canvas) {
  final points = pathPoints(graphic);
  final line = points.sublist(0, points.length - 3);
  final tip = line.last, approach = line.last - line[line.length - 2];
  final towardTarget = target.center - tip;
  expect(
    approach.dx * towardTarget.dy - approach.dy * towardTarget.dx,
    closeTo(0, .000001),
  );
  expect(
    approach.dx * towardTarget.dx + approach.dy * towardTarget.dy,
    greaterThan(0),
  );
  expect(approach.distance, greaterThanOrEqualTo(12));
  final head = points.sublist(points.length - 3);
  final headBounds = Rect.fromLTRB(
    head.map((p) => p.dx).reduce(math.min),
    head.map((p) => p.dy).reduce(math.min),
    head.map((p) => p.dx).reduce(math.max),
    head.map((p) => p.dy).reduce(math.max),
  ).inflate(1.5);
  expect(canvas.contains(headBounds.topLeft), true);
  expect(canvas.contains(headBounds.bottomRight), true);
  for (final rect in objects) {
    expect(
      headBounds.overlaps(rect),
      false,
      reason: 'The actual head must clear every object.',
    );
    for (var i = 1; i < line.length; i++) {
      expect(
        segmentCrossesInterior(line[i - 1], line[i], rect.inflate(12)),
        false,
      );
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Scene sharedNodeDiagram() {
    final first = connector();
    return Scene(
      graphics: [
        object('from', const Rect.fromLTWH(180, 200, 80, 100)),
        object('to', const Rect.fromLTWH(180, 20, 230, 110)),
        object('last', const Rect.fromLTWH(352, 200, 140, 100)),
        first,
        first.copyWith(
          id: 'next',
          sourceJson: {
            'FlutterConnection': {
              ...first.sourceJson['FlutterConnection'] as Map,
              'from': 'to',
              'to': 'last',
            },
          },
        ),
      ],
    );
  }

  test(
    'speech order cannot change native connector geometry or port ownership',
    () {
      final source = sharedNodeDiagram();
      expect(hasUnsafeClearanceConnection([source]), false);
      final next = source.copyWith(
        graphics: [
          ...source.graphics.take(3),
          source.graphics.last,
          source.graphics[3],
        ],
      );
      expect(validSyncCommit(source, next), true);
      for (final g in source.graphics.skip(3)) {
        final changed = next.graphics.singleWhere((v) => v.id == g.id);
        expect(changed.toJson(), g.toJson());
      }
      // Copy identity may change, but endpoint geometry and routing intent do not.
      final ids = {
        for (final (index, g) in next.graphics.indexed)
          g.id: 'copy-${next.graphics.length - index}',
      };
      final copy = next.copyWith(
        graphics: [
          for (final g in next.graphics)
            g.copyWith(
              id: ids[g.id],
              sourceJson: remapGraphicConnections(g, ids),
            ),
        ],
      );
      for (final g in next.graphics.skip(3)) {
        expect(copy.graphics.singleWhere((v) => v.id == ids[g.id]).svg, g.svg);
      }
    },
  );
  test('safe generated speech emphasis does not become a structural routing obstacle', () async {
    final source = sharedNodeDiagram();
    expect(hasUnsafeClearanceConnection([source]), false);
    final box = source.graphics
        .singleWhere((g) => g.id == 'to')
        .rect
        .inflate(4);
    final next = source.copyWith(
      graphics: [
        ...source.graphics,
        Graphic(
          id: 'accent',
          x: box.left,
          y: box.top,
          width: box.width,
          height: box.height,
          svg: '<svg xmlns="http://www.w3.org/2000/svg" width="108" height="98"><rect x="1" y="1" width="106" height="96" fill="none" stroke="blue"/></svg>',
          sourceJson: const {
            graphicSyncKey: {'generated': true, 'targetId': 'to'},
          },
        ),
      ],
    );
    expect(validSyncCommit(source, next), true);
    for (final g in source.graphics) {
      expect(
        next.graphics.singleWhere((v) => v.id == g.id).toJson(),
        g.toJson(),
      );
    }
    final art = ArtworkStore();
    final host = EditorCubit(art, project: DoodleProject(scenes: [source]));
    addTearDown(() async {
      await host.close();
      await art.dispose();
    });
    await host.rebuild();
    final project = host.state.project;
    expect(
      host.applySceneSynchronization(
        source: project,
        epoch: host.documentEpoch,
        revision: host.state.revision,
        scene: next,
      ),
      true,
    );
    expect(host.state.scene.toJson(), next.toJson());
    host.undo();
    expect(host.state.scene.toJson(), source.toJson());
    host.redo();
    expect(host.state.scene.toJson(), next.toJson());
  });
  test(
    'sequential relations use distinct ports and rebuild deterministically',
    () {
      final first = connector();
      final second = first.copyWith(
        id: 'next',
        sourceJson: {
          'FlutterConnection': {
            ...first.sourceJson['FlutterConnection'] as Map,
            'from': 'to',
            'to': 'last',
          },
        },
      );
      final scene = Scene(
        graphics: [
          object('from', const Rect.fromLTWH(40, 180, 100, 90)),
          object('to', const Rect.fromLTWH(200, 40, 100, 90)),
          object('last', const Rect.fromLTWH(410, 180, 100, 90)),
          first,
          second,
        ],
      );
      expect(hasUnsafeClearanceConnection([scene]), false);
      final a = scene.graphics[3].sourceJson['FlutterConnection'] as Map;
      final b = scene.graphics[4].sourceJson['FlutterConnection'] as Map;
      Offset port(dynamic v) =>
          Offset((v[0] as num).toDouble(), (v[1] as num).toDouble());
      expect(
        (port(a['resolvedToPort']) - port(b['resolvedFromPort'])).distance,
        greaterThanOrEqualTo(3 * clearancePortSeparationInStrokes),
      );
      final reopened = DoodleProject.decode(
        DoodleProject(scenes: [scene]).encode(),
      );
      expect(
        reopened.scenes.single.graphics.map((g) => g.toJson()),
        scene.graphics.map((g) => g.toJson()),
      );
      expect(
        resolveGraphicConnections(scene.graphics).map((g) => g.toJson()),
        scene.graphics.map((g) => g.toJson()),
      );
    },
  );
  test('routes around an intervening object in every orientation with an inward head and clear ink', () {
    for (final target in [
      const Rect.fromLTWH(460, 160, 60, 80),
      const Rect.fromLTWH(400, 40, 60, 80),
      const Rect.fromLTWH(100, 280, 60, 80),
      const Rect.fromLTWH(40, 40, 60, 80),
    ]) {
      final from = target.left < 100
          ? const Rect.fromLTWH(460, 160, 60, 80)
          : const Rect.fromLTWH(80, 160, 60, 80);
      final obstacle = const Rect.fromLTWH(260, 100, 80, 160);
      final scene = Scene(
        graphics: [
          object('from', from),
          object('to', target),
          object('other', obstacle),
          connector(),
        ],
      );
      expect(hasUnsafeClearanceConnection([scene]), false);
      expect(scene.graphics.map((g) => g.id), [
        'from',
        'to',
        'other',
        'connection',
      ]);
      checkArrow(
        scene.graphics.last,
        [from, target, obstacle],
        target,
        const Rect.fromLTWH(0, 0, 600, 400),
      );
    }
  });

  test('short elbow near a small obstacle cannot extend the head into the obstacle', () {
    const from = Rect.fromLTWH(40, 49, 20, 20);
    const to = Rect.fromLTWH(60, 0, 20, 20);
    const obstacle = Rect.fromLTWH(39, 13.8, 2, 2);
    final scene = Scene(
      graphics: [
        object('from', from),
        object('to', to),
        object('other', obstacle),
        connector(gap: 9, bounds: [-20, -20, 140, 120]),
      ],
    );
    expect(hasUnsafeClearanceConnection([scene]), false);
    // Check the same 9px gap separately; the full head envelope remains clear.
    final points = pathPoints(scene.graphics.last);
    final head = points.sublist(points.length - 3);
    final box = Rect.fromLTRB(
      head.map((p) => p.dx).reduce(math.min),
      head.map((p) => p.dy).reduce(math.min),
      head.map((p) => p.dx).reduce(math.max),
      head.map((p) => p.dy).reduce(math.max),
    ).inflate(1.5);
    expect(box.overlaps(obstacle), false);
    final line = points.sublist(0, points.length - 3);
    expect(
      (line.last - line[line.length - 2]).distance,
      greaterThanOrEqualTo(12),
    );
  });

  test(
    'unroutable or invalid input fails conservatively with bounded work',
    () {
      const from = Rect.fromLTWH(40, 40, 20, 20),
          to = Rect.fromLTWH(80, 40, 20, 20);
      for (final gap in [0.0, -1.0, double.nan, double.infinity]) {
        expect(
          routeWithClearance(
            from: from,
            to: to,
            obstacles: [],
            bounds: const Rect.fromLTWH(0, 0, 120, 100),
            clearance: gap,
          ),
          isNull,
        );
      }
      expect(
        routeWithClearance(
          from: from,
          to: to,
          obstacles: [const Rect.fromLTWH(0, 0, 120, 100)],
          bounds: const Rect.fromLTWH(0, 0, 120, 100),
          clearance: 4,
        ),
        isNull,
      );
      expect(
        routeWithClearance(
          from: from,
          to: to,
          obstacles: List.filled(maxClearanceRoutingObstacles + 1, from),
          bounds: const Rect.fromLTWH(0, 0, 120, 100),
          clearance: 4,
        ),
        isNull,
      );
    },
  );

  test('safe routing survives background save/reopen, movement and one Undo/Redo; blocked movement leaves history and source unchanged', () async {
    final scene = Scene(
      graphics: [
        object('from', const Rect.fromLTWH(80, 160, 60, 80)),
        object('to', const Rect.fromLTWH(460, 160, 60, 80)),
        connector(),
      ],
    );
    final project = DoodleProject(scenes: [scene]);
    final raw = project.toJson()
      ..['PreservedMetadata'] = 'x' * (projectDecodeInlineLimit + 1);
    final imported = await importProject(jsonEncode(raw), (_) async => null);
    expect(imported.project.toJson(), raw);
    final art = ArtworkStore();
    final host = EditorCubit(art, project: project);
    addTearDown(() async {
      await host.close();
      await art.dispose();
    });
    await host.rebuild();
    final before = host.state.project.encode();
    final invalid = scene.copyWith(
      graphics: [
        scene.graphics.first,
        scene.graphics[1].copyWith(x: 80),
        scene.graphics.last,
      ],
    );
    expect(hasUnsafeClearanceConnection([invalid]), true);
    host.replaceScene(invalid);
    expect(host.state.project.encode(), before);
    expect(host.canUndo, false);
    expect(host.state.error, connectionRoutingFailureMessage);
    final moved = scene.copyWith(
      graphics: [
        scene.graphics.first,
        scene.graphics[1].copyWith(y: 40),
        scene.graphics.last,
      ],
    );
    host.replaceScene(moved);
    await host.rebuild();
    expect(host.state.error, isNull);
    expect(host.canUndo, true);
    final after = host.state.project.encode();
    expect(after, isNot(before));
    host.undo();
    await host.rebuild();
    expect(host.state.project.encode(), before);
    host.redo();
    await host.rebuild();
    expect(host.state.project.encode(), after);
    expect(host.state.scene.graphics.first.sourceJson['Unrelated'], 'retained');
    final deleted = moved.copyWith(
      graphics: moved.graphics.where((g) => g.id != 'to').toList(),
    );
    expect(deleted.graphics.map((g) => g.id), ['from']);
  });
}
