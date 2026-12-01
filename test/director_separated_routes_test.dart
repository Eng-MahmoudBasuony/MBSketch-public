import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/connection_clearance.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/document/domain/graphic_connections.dart';

void main() {
  test('real graph routes reserve prior strokes, preserving legacy geometry, source units, order and timing', () {
    final raw = jsonDecode(
      File('test/fixtures/director_connections/ambiguous_routes.json')
          .readAsStringSync(),
    ) as Map;
    final graphics = (raw['graphics'] as List)
        .map((g) => Graphic.fromJson(Map<String, dynamic>.from(g)))
        .toList();
    final legacy = Scene(graphics: graphics);
    final upgraded = Scene(
      graphics: [
        for (final g in graphics)
          if (g.sourceJson['FlutterConnection'] is Map)
            g.copyWith(
              sourceJson: {
                ...g.sourceJson,
                'FlutterConnection': {
                  ...g.sourceJson['FlutterConnection'] as Map,
                  'routing': separatedConnectionRouting,
                },
              },
            )
          else
            g,
      ],
    );
    expect(
      hasUnsafeClearanceConnection([upgraded]),
      false,
      reason: jsonEncode([
        for (final g in upgraded.graphics)
          if (g.sourceJson['FlutterConnection'] is Map)
            {'name': g.name, ...g.sourceJson['FlutterConnection'] as Map},
      ]),
    );
    final paths = <List<Offset>>[];
    for (var i = 0; i < graphics.length; i++) {
      final old = legacy.graphics[i], next = upgraded.graphics[i];
      expect(next.id, old.id);
      expect(next.delay, old.delay);
      expect(next.duration, old.duration);
      final link = next.sourceJson['FlutterConnection'];
      if (link is! Map) {
        expect(next.toJson(), old.toJson());
        continue;
      }
      final points = [
        for (final p in link['resolvedPath'] as List)
          Offset((p[0] as num).toDouble(), (p[1] as num).toDouble()),
      ];
      for (final prior in paths) {
        for (var a = 1; a < points.length; a++) {
          for (var b = 1; b < prior.length; b++) {
            expect(
              Rect.fromPoints(points[a - 1], points[a])
                  .inflate(.01)
                  .overlaps(
                    Rect.fromPoints(prior[b - 1], prior[b]).inflate(.01),
                  ),
              false,
              reason:
                  'Distinct directed relations cannot form a false junction',
            );
          }
        }
      }
      paths.add(points);
    }
    expect(paths, hasLength(4));
    final reopened = Scene.fromJson(jsonDecode(jsonEncode(upgraded.toJson())));
    expect(reopened.toJson(), upgraded.toJson());
    final reordered = upgraded.copyWith(
      graphics: upgraded.graphics.reversed.toList(),
    );
    for (final g in upgraded.graphics.where(
      (g) => g.sourceJson['FlutterConnection'] is Map,
    )) {
      expect(reordered.graphics.singleWhere((x) => x.id == g.id).svg, g.svg);
    }
    expect(
      Scene.fromJson(legacy.toJson()).toJson(),
      legacy.toJson(),
      reason: 'Existing v1 saved routes are not silently upgraded',
    );
  });
  test('sixteen relations in four disjoint route bounds stay independent and valid', () {
    final raw = jsonDecode(
      File('test/fixtures/director_connections/ambiguous_routes.json')
          .readAsStringSync(),
    ) as Map;
    final base = (raw['graphics'] as List)
        .map((g) => Graphic.fromJson(Map<String, dynamic>.from(g)))
        .toList();
    final graphics = <Graphic>[];
    for (var copy = 0; copy < 4; copy++) {
      final ids = {for (final g in base) g.id: '$copy-${g.id}'};
      final dx = (copy % 2) * 960.0, dy = (copy ~/ 2) * 540.0;
      for (final g in base) {
        final link = g.sourceJson['FlutterConnection'];
        graphics.add(
          g.copyWith(
            id: ids[g.id],
            x: g.x + dx,
            y: g.y + dy,
            sourceJson: {
              ...g.sourceJson,
              if (link is Map)
                'FlutterConnection': {
                  ...link,
                  'from': ids[link['from']],
                  'to': ids[link['to']],
                  'routing': separatedConnectionRouting,
                  'bounds': [dx, dy, 960.0, 540.0],
                },
            },
          ),
        );
      }
    }
    final scene = Scene(graphics: graphics);
    expect(hasUnsafeClearanceConnection([scene]), false);
    expect(scene.graphics.map((g) => g.id), graphics.map((g) => g.id));
    expect(
      scene.graphics.where((g) => g.sourceJson['FlutterConnection'] is Map),
      hasLength(16),
    );
  });
}
