import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/features/video_annotation/application/video_ink_plan.dart';
import 'package:mbsketch/features/video_annotation/application/video_ink_renderer.dart';
import 'package:mbsketch/features/video_annotation/domain/annotation_timing.dart';
import 'package:mbsketch/features/video_annotation/domain/frame_transform.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking_path.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking_region.dart';
import 'package:mbsketch/features/video_annotation/domain/video_annotation_document.dart';
import 'package:mbsketch/features/video_annotation/domain/video_source.dart';
import 'package:mbsketch/features/video_annotation/domain/video_tracking_target.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('overlay stays transparent, tracks actual PTS and hides on loss; held image still draws', () async {
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final identity = TrackingIdentity(
      videoFingerprint: 'video',
      targetId: 'target',
      targetRevision: 0,
    );
    final document = VideoAnnotationDocument(
      id: 'document',
      title: 'شرح',
      drawingSettings: const ProjectSettings(hand: 4),
      source: VideoSource(
        path: '/video',
        fingerprint: 'video',
        width: 960,
        height: 540,
        duration: const Duration(seconds: 4),
        frameTimes: [
          Duration.zero,
          const Duration(seconds: 1),
          const Duration(seconds: 2),
        ],
      ),
      targets: [
        VideoTrackingTarget(
          identity: identity,
          anchorTime: Duration.zero,
          region: TrackingRegion(10, 10, 400, 100),
          viewport: TrackingRegion(0, 0, 800, 500),
          path: TrackingPath(
            identity: identity,
            samples: [
              TrackingSample(
                presentationTime: Duration.zero,
                status: TrackingStatus.valid,
                transform: FrameTransform.identity,
              ),
              TrackingSample(
                presentationTime: const Duration(seconds: 1),
                status: TrackingStatus.valid,
                transform: FrameTransform(1, 0, 100, 0, 1, 50),
              ),
              TrackingSample(
                presentationTime: const Duration(seconds: 2),
                status: TrackingStatus.lost,
              ),
            ],
          ),
        ),
      ],
      annotations: [
        VideoAnnotation(
          targetId: 'target',
          graphic: Graphic(
            id: 'ink',
            x: 10,
            y: 10,
            width: 400,
            height: 100,
            svg: '<svg xmlns="http://www.w3.org/2000/svg" width="400" height="100"><path d="M0 50H400" stroke="blue" stroke-width="5" fill="none"/></svg>',
          ),
          timing: AnnotationTiming(
            start: Duration.zero,
            drawDuration: const Duration(seconds: 1),
          ),
        ),
      ],
    );
    final plan = await VideoInkPlan.prepare(document, store);
    expect(plan.ink.single.viewport, const ui.Rect.fromLTWH(0, 0, 800, 500));
    final renderer = VideoInkRenderer(DoodleRenderer(store));
    Future<List<int>> pixels(
      Duration frame,
      Duration clock, {
      VideoInkPlan? prepared,
      Map<String, ui.Offset> offsets = const {},
    }) async {
      final recorder = ui.PictureRecorder();
      renderer.paint(
        ui.Canvas(recorder),
        const ui.Size(960, 540),
        prepared ?? plan,
        annotationOffsets: offsets,
        displayedFrame: frame,
        clockTime: clock,
        usePreviewCache: false,
      );
      final picture = recorder.endRecording();
      final image = await picture.toImage(960, 540);
      picture.dispose();
      try {
        return (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
            .buffer
            .asUint8List()
            .toList();
      } finally {
        image.dispose();
      }
    }

    // Transient pointer translation must match committed preview/export
    // geometry, including tracking and partial reveal. No plan is rebuilt by
    // the transient renderer path; only the final candidate is compiled here.
    final annotation = document.annotations.single;
    final shifted = await VideoInkPlan.prepare(
      document.copyWith(
        annotations: [
          VideoAnnotation(
            graphic: annotation.graphic.copyWith(
              x: annotation.graphic.x + 20,
              y: annotation.graphic.y + 10,
            ),
            timing: annotation.timing,
            targetId: annotation.targetId,
          ),
        ],
      ),
      store,
      previous: plan,
    );
    for (final clock in [
      const Duration(milliseconds: 250),
      const Duration(milliseconds: 750),
      const Duration(seconds: 1),
    ]) {
      final displayed = clock < const Duration(seconds: 1)
          ? Duration.zero
          : clock;
      expect(
        await pixels(
          displayed,
          clock,
          offsets: {'ink': const ui.Offset(20, 10)},
        ),
        await pixels(displayed, clock, prepared: shifted),
        reason:
            'drag preview and committed renderer must paint the same pixels',
      );
    }
    final early = await pixels(
      Duration.zero,
      const Duration(milliseconds: 250),
    );
    final late = await pixels(Duration.zero, const Duration(milliseconds: 750));
    int alpha(List<int> values) =>
        values.indexed.where((p) => p.$1 % 4 == 3 && p.$2 > 0).length;
    expect(alpha(early), greaterThan(0));
    expect(alpha(late), greaterThan(alpha(early)));
    expect(late[3], 0); // No whiteboard background on top of source footage.
    final moved = await pixels(
      const Duration(seconds: 1),
      const Duration(seconds: 1),
    );
    expect(moved[(110 * 960 + 250) * 4 + 3], greaterThan(0));
    expect(moved[(60 * 960 + 250) * 4 + 3], 0);
    expect(
      alpha(
        await pixels(const Duration(seconds: 2), const Duration(seconds: 2)),
      ),
      0,
    );
    expect(
      alpha(
        await pixels(
          const Duration(milliseconds: 1500),
          const Duration(seconds: 2),
        ),
      ),
      0,
    );
  });
  test('hand endpoint is deferred above later annotation layers and disappears when drawing completes', () async {
    final store = ArtworkStore();
    addTearDown(store.dispose);
    await store.loadHands();
    final document = VideoAnnotationDocument(
      id: 'document',
      title: 'hands',
      source: VideoSource(
        path: '/video',
        fingerprint: 'video',
        width: 960,
        height: 540,
        duration: const Duration(seconds: 5),
        frameTimes: [Duration.zero],
      ),
      drawingSettings: const ProjectSettings(hand: 0),
      annotations: [
        VideoAnnotation(
          graphic: Graphic(
            id: 'line',
            x: 10,
            y: 10,
            width: 400,
            height: 100,
            svg: '<svg xmlns="http://www.w3.org/2000/svg" width="400" height="100"><path d="M0 50H400" stroke="blue" stroke-width="5" fill="none"/></svg>',
          ),
          timing: AnnotationTiming(
            start: const Duration(seconds: 1),
            drawDuration: const Duration(seconds: 1),
          ),
        ),
        VideoAnnotation(
          graphic: Graphic(
            id: 'panel',
            width: 960,
            height: 540,
            svg: '<svg xmlns="http://www.w3.org/2000/svg" width="960" height="540"><rect width="960" height="540" fill="white"/></svg>',
          ),
          timing: AnnotationTiming(
            start: Duration.zero,
            drawDuration: const Duration(milliseconds: 100),
          ),
        ),
      ],
    );
    final plan = await VideoInkPlan.prepare(document, store);
    final renderer = VideoInkRenderer(DoodleRenderer(store));
    Future<List<int>> render(Duration time, bool hand) async {
      final recorder = ui.PictureRecorder();
      renderer.paint(
        ui.Canvas(recorder),
        const ui.Size(960, 540),
        plan,
        displayedFrame: Duration.zero,
        clockTime: time,
        showHand: hand,
        usePreviewCache: false,
      );
      final picture = recorder.endRecording();
      final image = await picture.toImage(960, 540);
      picture.dispose();
      try {
        return (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
            .buffer
            .asUint8List()
            .toList();
      } finally {
        image.dispose();
      }
    }

    expect(
      await render(const Duration(milliseconds: 1500), true),
      isNot(await render(const Duration(milliseconds: 1500), false)),
    );
    expect(
      await render(const Duration(seconds: 2), true),
      await render(const Duration(seconds: 2), false),
    );
  });
}
