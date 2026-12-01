import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/reference_studio/data/reference_image_ai_io.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_region_policy.dart';
import 'package:mbsketch/features/script_studio/data/studio_ai_io.dart';

import 'script_studio_rpc_test.dart' show FakeRpc;

class RegionPlanner extends LocalStudioAi {
  RegionPlanner() : super(FakeRpc());
  String? instructions, model;
  Uint8List? pixels;
  Duration? deadline;
  Map<String, dynamic>? schema;
  final parts = [
    {
      'name': 'Complete folder and its label',
      'x': .1,
      'y': .2,
      'width': .3,
      'height': .4,
      'contours': [
        [
          [0, 0],
          [1, 0],
          [1, 1],
        ],
      ],
    },
  ];

  @override
  Future<Map<String, dynamic>> generate({
    required String model,
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    String effort = '',
    Uint8List? image,
    Duration responseTimeout = const Duration(minutes: 4),
  }) async {
    this.model = model;
    this.instructions = instructions;
    this.schema = schema;
    pixels = image;
    deadline = responseTimeout;
    return {'parts': parts};
  }
}

void main() {
  test('manual studio retains layer editing while director requests intact teaching units through the same contour contract', () async {
    final pixels = Uint8List.fromList([1, 2, 3]);
    final manualPlanner = RegionPlanner(), directorPlanner = RegionPlanner();
    final manual = CodexReferenceImageAi(
      FakeRpc(),
      home: Directory.systemTemp,
      segmenter: manualPlanner,
    );
    final director = CodexReferenceImageAi(
      FakeRpc(),
      home: Directory.systemTemp,
      segmenter: directorPlanner,
      regionPurpose: ReferenceRegionPurpose.completeTeachingUnits,
    );
    addTearDown(manual.close);
    addTearDown(director.close);
    for (final (client, planner) in [
      (manual, manualPlanner),
      (director, directorPlanner),
    ]) {
      expect(
        await client.regions(model: 'selected-model', image: pixels),
        planner.parts,
      );
      expect(planner.model, 'selected-model');
      expect(planner.pixels, same(pixels));
      expect(planner.deadline, const Duration(minutes: 10));
    }
    expect(manualPlanner.schema, directorPlanner.schema);
    expect(
      manualPlanner.instructions,
      contains(
        'Keep reliable foreground files, lettering and connectors separate',
      ),
    );
    expect(
      directorPlanner.instructions,
      isNot(
        contains(
          'Keep reliable foreground files, lettering and connectors separate',
        ),
      ),
    );
    expect(
      directorPlanner.instructions,
      contains('A folder body and its own printed name form one unit'),
    );
    expect(
      directorPlanner.instructions,
      contains('Never invent a hidden border'),
    );
  });
}
