import '../support/async_test_driver.dart';

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/domain/sessions/video_playback_cubit.dart';
import 'package:mbsketch/features/video_annotation/domain/frame_transform.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking_path.dart';
import 'package:mbsketch/features/video_annotation/presentation/widgets/video_tracking_outline.dart';

import 'video_document_test.dart' as fixture;
import 'video_playback_cubit_test.dart' show Player;

void main() {
  test(
    'shared matrix maps affine columns and replaces stale buffer values',
    () {
      final matrix = Float64List.fromList(List.filled(16, 99));
      FrameTransform(
        2,
        3,
        4,
        5,
        6,
        7,
      ).writeMatrix4(matrix, translationScale: .5);
      expect(matrix, [2, 5, 0, 0, 3, 6, 0, 0, 0, 0, 1, 0, 2, 3.5, 0, 1]);
      expect(
        () => FrameTransform.identity.writeMatrix4(Float64List(15)),
        throwsArgumentError,
      );
    },
  );
  testWidgets(
    'review-only bounds move with actual PTS and disappear on target loss',
    (tester) async {
      final player = Player();
      final clock = VideoPlaybackCubit(player);
      final target = fixture.target(
        path: TrackingPath(
          identity: fixture.targetIdentity,
          samples: [
            fixture.sample(0),
            TrackingSample(
              presentationTime: fixture.us(13000),
              status: TrackingStatus.valid,
              transform: FrameTransform(1, 0, 10, 0, 1, 20),
            ),
            TrackingSample(
              presentationTime: fixture.us(41000),
              status: TrackingStatus.lost,
            ),
          ],
        ),
      );
      await clock.load(fixture.source());
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 100,
              height: 100,
              child: RepaintBoundary(
                key: key,
                child: ColoredBox(
                  color: Colors.white,
                  child: VideoTrackingOutline(playback: clock, target: target),
                ),
              ),
            ),
          ),
        ),
      );
      final snapshots = <Uint8List>[];
      for (final time in [0, 13000, 41000]) {
        await clock.seekTo(fixture.us(time));
        await tester.pump();
        await tester.runAsync(() async {
          final image =
              await (key.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary)
                  .toImage();
          try {
            snapshots.add(
              Uint8List.fromList(
                (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
                    .buffer
                    .asUint8List(),
              ),
            );
          } finally {
            image.dispose();
          }
        });
      }
      bool ink(Uint8List frame, int x, int y) {
        final offset = (y * 100 + x) * 4;
        return frame[offset] < 245 ||
            frame[offset + 1] < 245 ||
            frame[offset + 2] < 245;
      }

      expect(ink(snapshots[0], 10, 10), isTrue);
      expect(ink(snapshots[1], 10, 10), isFalse);
      expect(ink(snapshots[1], 20, 30), isTrue);
      expect(ink(snapshots[2], 20, 30), isFalse);
      await tester.pumpWidget(const SizedBox());
      await disposeWidgetFixture(tester, () async {
        await clock.close();
        await player.close();
      });
    },
  );
}
