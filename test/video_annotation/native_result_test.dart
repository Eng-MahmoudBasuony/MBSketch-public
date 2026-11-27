import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/application/tracking_engine.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking_path.dart';
import 'package:mbsketch/features/video_annotation/domain/frame_transform.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking_region.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/native_tracking_result.dart';

void main() {
  final identity = TrackingIdentity(
    videoFingerprint: 'source',
    targetId: 'target',
    targetRevision: 0,
  );
  final request = TrackingRequest(
    identity: identity,
    start: Duration.zero,
    end: const Duration(seconds: 1),
  );
  Map<String, Object?> sample(int time, String status, Object? transform) => {
    'timeUs': time,
    'status': status,
    'transform': transform,
  };
  final matrix = [
    [1, 0, 0],
    [0, 1, 0],
  ];
  test(
    'native result retains VFR PTS and invalid states without stale geometry',
    () {
      final result = decodeNativeTrackingResult({
        'frames': 3,
        'samples': [
          sample(0, 'valid', matrix),
          sample(13333, 'valid', matrix),
          sample(40000, 'cut', null),
        ],
      }, request);
      expect(result.identity, identity);
      expect(result.samples.map((s) => s.presentationTime.inMicroseconds), [
        0,
        13333,
        40000,
      ]);
      expect(result.samples.last.transform, isNull);
      expect(result.sampleAtFrame(const Duration(microseconds: 33333)), isNull);
    },
  );
  test('partial segments compose with the preserved document anchor', () {
    final result = decodeNativeTrackingResult(
      {
        'frames': 1,
        'samples': [
          sample(0, 'valid', [
            [2, 0, 3],
            [0, 2, 4],
          ]),
        ],
      },
      request,
      anchorTransform: FrameTransform(1, 0, 10, 0, 1, 20),
    );
    expect(result.samples.single.transform!.map(0, 0), (x: 23.0, y: 44.0));
    expect(result.samples.single.transform!.map(2, 3), (x: 27.0, y: 50.0));
    final corrected = result.withManualSample(
      TrackingSample(
        presentationTime: Duration.zero,
        status: TrackingStatus.valid,
        origin: TrackingSampleOrigin.manual,
        transform: FrameTransform.identity,
      ),
    );
    final merged = corrected.replaceAnalysis(
      resultIdentity: identity,
      start: Duration.zero,
      end: const Duration(seconds: 1),
      replacements: result.samples,
    );
    expect(merged.samples.single, same(corrected.samples.single));
    expect(
      () => result.withManualSample(result.samples.single),
      throwsArgumentError,
    );
  });
  test('truncated, malformed and outside-interval results are rejected', () {
    for (final value in [
      null,
      {},
      {'frames': 0, 'samples': []},
      {
        'frames': 2,
        'samples': [sample(0, 'valid', matrix)],
      },
      {
        'frames': 1,
        'samples': [sample(1000000, 'valid', matrix)],
      },
      {
        'frames': 1,
        'samples': [sample(0, 'future', matrix)],
      },
      {
        'frames': 1,
        'samples': [
          sample(0, 'valid', [
            [1, 0],
            [0, 1],
          ]),
        ],
      },
    ]) {
      expect(
        () => decodeNativeTrackingResult(value, request),
        throwsFormatException,
      );
    }
    for (final values in [
      [sample(0, 'lost', matrix)],
      [sample(0, 'valid', null)],
      [sample(0, 'valid', matrix), sample(0, 'valid', matrix)],
      [
        sample(0, 'valid', [
          [double.nan, 0, 0],
          [0, 1, 0],
        ]),
      ],
    ]) {
      expect(
        () => decodeNativeTrackingResult({
          'frames': values.length,
          'samples': values,
        }, request),
        throwsArgumentError,
      );
    }
  });
  test('native pixel region rejects invalid dimensions and ABI overflow', () {
    expect(TrackingRegion(0, 0, 8, 8).toCoordinates(), [0, 0, 8, 8]);
    for (final values in [
      [-1, 0, 8, 8],
      [0, 0, 7, 8],
      [TrackingRegion.maximumCoordinate, 0, 8, 8],
    ]) {
      expect(
        () => TrackingRegion(values[0], values[1], values[2], values[3]),
        throwsArgumentError,
      );
    }
  });
}
