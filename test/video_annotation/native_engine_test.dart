import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/application/tracking_engine.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking_path.dart';
import 'package:mbsketch/features/video_annotation/domain/frame_transform.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking_region.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/native_tracking_engine.dart';

const enabled = bool.fromEnvironment('VIDEO_NATIVE_TRACKING');
void main() {
  test(
    'actual native adapter returns original PTS and owns cancellation cleanup',
    () async {
      final root = Directory.current.path;
      final identity = TrackingIdentity(
        videoFingerprint: 'controlled-browser-fixture',
        targetId: 'row',
        targetRevision: 0,
      );
      final engine = NativeTrackingEngine(
        executable:
            '$root/artifacts/video-annotation/native-proof-package-01/video-tracking-worker',
        resolveInput: (id) async => NativeTrackingInput(
          videoPath: '$root/artifacts/video-annotation/browser-scroll-01.mov',
          identity: identity,
          target: TrackingRegion(160, 593, 730, 35),
          viewport: TrackingRegion(0, 85, 1182, 875),
          anchorTransform: FrameTransform(1, 0, 10, 0, 1, 20),
        ),
      );
      final request = TrackingRequest(
        identity: identity,
        start: const Duration(seconds: 1),
        end: const Duration(seconds: 3),
      );
      final operation = engine.begin(request);
      final path = await operation.result;
      expect(path.samples, isNotEmpty);
      expect(path.samples.first.transform!.map(0, 0), (x: 10.0, y: 20.0));
      expect(
        path.samples.every(
          (s) =>
              s.presentationTime >= request.start &&
              s.presentationTime < request.end,
        ),
        isTrue,
      );
      expect(
        path.samples.every((s) => s.status == TrackingStatus.valid),
        isTrue,
      );
      operation.cancel();
      operation.cancel();
      final beforeDirectories = await Directory.systemTemp
          .list()
          .where(
            (entry) =>
                entry is Directory &&
                entry.path.contains('mbsketch-video-tracking-'),
          )
          .map((entry) => entry.path)
          .toSet();
      final waiting = engine.begin(
        TrackingRequest(
          identity: identity,
          start: Duration.zero,
          end: const Duration(seconds: 30),
        ),
      );
      final rejected = expectLater(waiting.result, throwsStateError);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      waiting.cancel();
      waiting.cancel();
      await rejected;
      final remainingDirectories = await Directory.systemTemp
          .list()
          .where(
            (entry) =>
                entry is Directory &&
                entry.path.contains('mbsketch-video-tracking-'),
          )
          .map((entry) => entry.path)
          .toSet();
      expect(remainingDirectories.difference(beforeDirectories), isEmpty);
      final stale = NativeTrackingEngine(
        executable: engine.executable,
        resolveInput: (id) async => NativeTrackingInput(
          videoPath: 'unused',
          identity: TrackingIdentity(
            videoFingerprint: 'other',
            targetId: 'row',
            targetRevision: 0,
          ),
          target: TrackingRegion(0, 0, 8, 8),
          viewport: TrackingRegion(0, 0, 8, 8),
        ),
      );
      await expectLater(stale.begin(request).result, throwsStateError);
    },
    skip: !enabled,
    timeout: const Timeout(Duration(seconds: 30)),
  );
}
