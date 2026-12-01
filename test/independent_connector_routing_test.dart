import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/document/domain/connection_clearance.dart';
import 'package:mbsketch/core/document/domain/graphic_connections.dart';
import 'package:mbsketch/features/reference_studio/application/animation/illustrated_connections.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/core/generation/contracts/studio_ai.dart';

import 'dart:typed_data';

import 'script_studio_test.dart' show FakeStudioAi;

class RecordedRelationships extends FakeStudioAi implements VisualStudioAi {
  RecordedRelationships(this.links);
  final Object links;
  @override
  Future<Map<String, dynamic>> generateVisual({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    required Uint8List image,
  }) async => {'links': links};
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('dense reported layout automatically finds safe independent routes and preserves spatial paths across timing order and reopening', () async {
    final fixture = jsonDecode(
      await File(
        'test/fixtures/independent_timing/without_pub_native_layout.json',
      ).readAsString(),
    ) as Map;
    final source = Scene(
      graphics: [
        for (final p in fixture['units'])
          Graphic(
            id: p['id'],
            name: p['name'],
            x: p['bounds'][0] * 960.0,
            y: p['bounds'][1] * 540.0,
            width: p['bounds'][2] * 960.0,
            height: p['bounds'][3] * 540.0,
            duration: 2,
            delay: .1,
            sourceJson: const {'retained': 'source'},
          ),
      ],
    );
    final original = jsonEncode(source.toJson());
    final result =
        await IllustratedConnections(RecordedRelationships(fixture['links']))
            .compose(
              board: ReferenceBoard(
                title: 'Layout',
                prompt: fixture['source'],
                sourceScript: fixture['source'],
                image: 'AA==',
              ),
              scene: source,
              canvas: const Size(960, 540),
              model: 'test',
              active: () => true,
              allowDensePreparation: true,
            );
    expect(hasUnsafeClearanceConnection([result]), false);
    expect(result.graphics.length, source.graphics.length + 11);
    expect(
      result.graphics.map((g) => g.id).toSet().length,
      result.graphics.length,
    );
    expect(jsonEncode(source.toJson()), original);
    final subjects = result.graphics
        .where((g) => g.sourceJson['FlutterConnection'] == null)
        .toList();
    expect(subjects.map((g) => g.id), source.graphics.map((g) => g.id));
    for (var i = 0; i < subjects.length; i++) {
      expect(subjects[i].sourceJson, source.graphics[i].sourceJson);
      expect(subjects[i].duration, source.graphics[i].duration);
      expect(subjects[i].delay, source.graphics[i].delay);
    }
    final arrows = result.graphics
        .where((g) => g.sourceJson['FlutterConnection'] is Map)
        .toList();
    final expected = {for (final g in arrows) g.id: g.svg};
    expect(
      arrows.every(
        (g) =>
            (g.sourceJson['FlutterConnection']
                    as Map)[clearancePreparationOrderKey]
                is int,
      ),
      true,
    );
    final reversed = result.copyWith(
      graphics: result.graphics.reversed.toList(),
    );
    final reopened = Scene.fromJson(jsonDecode(jsonEncode(reversed.toJson())));
    expect(hasUnsafeClearanceConnection([reopened]), false);
    for (final g in reopened.graphics.where(
      (g) => expected.containsKey(g.id),
    )) {
      expect(g.svg, expected[g.id]);
    }
    final remappedIds = {
      for (final g in result.graphics) g.id: 'copied-${g.id}',
    };
    final copied = result.copyWith(
      graphics: [
        for (final g in result.graphics.reversed)
          g.copyWith(
            id: remappedIds[g.id],
            sourceJson: remapGraphicConnections(g, remappedIds),
          ),
      ],
    );
    expect(hasUnsafeClearanceConnection([copied]), false);
    for (final arrow in arrows) {
      expect(
        copied.graphics.singleWhere((g) => g.id == remappedIds[arrow.id]).svg,
        arrow.svg,
      );
    }
    final candidates = clearancePreparationCandidates(result.graphics);
    expect(
      candidates.length,
      lessThanOrEqualTo(maxClearancePreparationCandidates),
    );
    expect(
      candidates,
      clearancePreparationCandidates(result.graphics.reversed.toList()),
    );
  }, timeout: const Timeout(Duration(minutes: 3)));
}
