import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking_correction.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking_path.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking_region.dart';

void main() {
  test(
    'imprecise box height keeps uniform zoom so drawing remains supported',
    () {
      final sample = TrackingCorrection.fromRegions(
        frame: Duration.zero,
        original: TrackingRegion(10, 10, 20, 20),
        observed: TrackingRegion(50, 60, 40, 41),
        viewport: TrackingRegion(0, 0, 120, 120),
      );
      expect(sample.transform!.a, 2);
      expect(sample.transform!.d, 2);
      final centre = sample.transform!.map(20, 20);
      expect([centre.x, centre.y], [70, 80.5]);
      expect(
        () => TrackingCorrection.fromRegions(
          frame: Duration.zero,
          original: TrackingRegion(10, 10, 20, 20),
          observed: TrackingRegion(50, 0, 40, 8),
          viewport: TrackingRegion(0, 0, 100, 100),
        ),
        throwsArgumentError,
      );
    },
  );
  test('explicit correction maps all corners, including zoom, without interpolation', () {
    final sample = TrackingCorrection.fromRegions(
      frame: const Duration(microseconds: 13000),
      original: TrackingRegion(100, 200, 300, 40),
      observed: TrackingRegion(150, 260, 450, 60),
      viewport: TrackingRegion(0, 0, 1000, 1000),
    );
    expect(sample.origin, TrackingSampleOrigin.manual);
    expect(sample.presentationTime.inMicroseconds, 13000);
    final top = sample.transform!.map(100, 200);
    final bottom = sample.transform!.map(400, 240);
    expect([top.x, top.y, bottom.x, bottom.y], [150, 260, 600, 320]);
  });
  test(
    'correction rejects a box crossing the content area and negative time',
    () {
      for (final frame in [Duration.zero, const Duration(microseconds: -1)]) {
        expect(
          () => TrackingCorrection.fromRegions(
            frame: frame,
            original: TrackingRegion(10, 10, 20, 20),
            observed: TrackingRegion(0, 0, 20, 20),
            viewport: TrackingRegion(10, 10, 90, 90),
          ),
          throwsArgumentError,
        );
      }
    },
  );
}
