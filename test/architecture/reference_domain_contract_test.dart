import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/reference_studio/domain/animation/reference_animation_checkpoint.dart'
    as checkpoint;
import 'package:mbsketch/features/reference_studio/application/animation/reference_animation_checkpoint.dart'
    as legacy_checkpoint;
import 'package:mbsketch/features/reference_studio/domain/reference_cutout_geometry.dart'
    as geometry;
import 'package:mbsketch/features/reference_studio/application/processing/reference_cutout.dart'
    as processor;

void main() {
  test(
    'checkpoint relocation retains saved fields, defaults and public type',
    () {
      const source = legacy_checkpoint.ReferenceAnimationCheckpoint(
        sourceRepairs: 1,
        regionRepairs: 2,
        relationshipIssues: ['Review the shared connector'],
        pendingSourceRepair: 'Retain the original labels',
      );
      expect(source, isA<checkpoint.ReferenceAnimationCheckpoint>());
      expect(
        checkpoint.ReferenceAnimationCheckpoint.fromJson(source.toJson())
            .toJson(),
        source.toJson(),
      );
      expect(
        () => checkpoint.ReferenceAnimationCheckpoint.fromJson({
          ...source.toJson(),
          'sourceRepairs': checkpoint.referenceAnimationRepairLimit + 1,
        }),
        throwsFormatException,
      );
    },
  );

  test('domain contours retain serialization, immutability and processor entry point', () {
    final saved = [
      [
        [.1, .1],
        [.9, .1],
        [.9, .9],
        [.1, .9],
      ],
    ];
    final contours = geometry.readCutoutContours(saved);
    expect(geometry.cutoutJson(contours), saved);
    expect(processor.cutoutJson(processor.readCutoutContours(saved)), saved);
    expect(() => contours.clear(), throwsUnsupportedError);
    expect(() => contours.first.clear(), throwsUnsupportedError);
    expect(
      () => geometry.readCutoutContours([
        [
          [-1, 0],
          [1, 0],
          [1, 1],
        ],
      ]),
      throwsFormatException,
    );
    expect(
      () => processor.readCutoutContours([
        [
          [0, 0],
          [.5, .5],
          [1, 1],
        ],
      ]),
      throwsFormatException,
    );
  });
}
