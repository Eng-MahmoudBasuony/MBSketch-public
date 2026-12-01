import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/connection_clearance.dart';
import 'package:mbsketch/core/document/domain/project.dart';

// Explicit preparation-only benchmark. It does not measure frames, dragging,
// memory or semantic equivalence of legacy curves and obstacle-aware routes.
void main() {
  test('matched native connector preparation workloads', () async {
    final fixtures = <String, List<Graphic>>{};
    const realPath = String.fromEnvironment('ROUTING_REAL_PROJECT');
    if (realPath.isNotEmpty) {
      final real = DoodleProject.decode(await File(realPath).readAsString());
      final diagram = real.scenes.firstWhere(
        (s) => s.graphics.any((g) => g.sourceJson['FlutterConnection'] is Map),
      );
      fixtures['actual-recorded-board'] = diagram.graphics;
    }
    for (final count in [8, 32]) {
      final columns = math.sqrt(count * 16 / 9).ceil();
      final rows = (count / columns).ceil();
      final cellWidth = 880 / columns, cellHeight = 460 / rows;
      fixtures['$count-objects'] = [
        for (var i = 0; i < count; i++)
          Graphic(
            id: 'unit-$i',
            x: 40 + i % columns * cellWidth,
            y: 40 + i ~/ columns * cellHeight,
            width: cellWidth * .35,
            height: cellHeight * .3,
            sourceJson: const {'preserved': true},
          ),
        for (var i = 0; i < count ~/ 2; i++)
          Graphic(
            id: 'link-$i',
            sourceJson: {
              'FlutterConnection': {
                'from': 'unit-$i',
                'to': 'unit-${i + count ~/ 2}',
                'arrow': true,
                'routing': clearanceConnectionRouting,
                'strokeWidth': 3,
                'gap': 12,
                'bounds': [0, 0, 960, 540],
              },
            },
          ),
      ];
    }
    final report = <Map<String, Object?>>[];
    for (final entry in fixtures.entries) {
      for (final clearance in [false, true]) {
        final graphics = [
          for (final g in entry.value)
            if (g.sourceJson['FlutterConnection'] is Map)
              g.copyWith(
                sourceJson: {
                  ...g.sourceJson,
                  'FlutterConnection': {
                    ...g.sourceJson['FlutterConnection'] as Map,
                    if (!clearance) 'routing': 'legacy-default',
                  },
                },
              )
            else
              g,
        ];
        final original = jsonEncode(graphics.map((g) => g.toJson()).toList());
        final micros = <int>[];
        late Scene prepared;
        for (var run = 0; run < 23; run++) {
          final clock = Stopwatch()..start();
          prepared = Scene(graphics: graphics);
          clock.stop();
          if (run >= 3) micros.add(clock.elapsedMicroseconds);
        }
        expect(jsonEncode(graphics.map((g) => g.toJson()).toList()), original);
        expect(
          prepared.graphics.map((g) => g.id).toList(),
          graphics.map((g) => g.id).toList(),
        );
        micros.sort();
        report.add({
          'fixture': entry.key,
          'policy': clearance ? clearanceConnectionRouting : 'legacy-default',
          'samples': micros.length,
          'medianMs': micros[micros.length ~/ 2] / 1000,
          'p95Ms': micros[(micros.length * .95).ceil() - 1] / 1000,
          'maxMs': micros.last / 1000,
          'rejectedRoutes': prepared.graphics
              .where(
                (g) =>
                    (g.sourceJson['FlutterConnection']
                        as Map?)?['routeValid'] ==
                    false,
              )
              .length,
        });
      }
    }
    const output = String.fromEnvironment('ROUTING_PROFILE_OUTPUT');
    final result = {
      'scope': 'Preparation only; matched inputs with legacy and opt-in routing. No frame-time, interaction-latency, memory or zero-lag claim.',
      'results': report,
    };
    if (output.isNotEmpty) {
      await File(output)
          .writeAsString(const JsonEncoder.withIndent('  ').convert(result));
    }
    // ignore: avoid_print
    print(jsonEncode(result));
  });
}
