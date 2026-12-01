import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/video_annotation/application/video_ink_plan.dart';
import 'package:mbsketch/features/video_annotation/domain/annotation_timing.dart';
import 'package:mbsketch/features/video_annotation/domain/frame_transform.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking_path.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking_region.dart';
import 'package:mbsketch/features/video_annotation/domain/video_annotation_document.dart';
import 'package:mbsketch/features/video_annotation/domain/video_source.dart';
import 'package:mbsketch/features/video_annotation/domain/video_tracking_target.dart';

Duration ms(int value) => Duration(milliseconds: value);
VideoAnnotationDocument fixture() {
  final identity = TrackingIdentity(
    videoFingerprint: 'video',
    targetId: 'target',
    targetRevision: 0,
  );
  return VideoAnnotationDocument(
    id: 'document',
    title: 'شرح',
    source: VideoSource(
      path: '/video.mov',
      fingerprint: 'video',
      width: 1920,
      height: 1080,
      duration: ms(2000),
      frameTimes: [ms(0), ms(40), ms(90)],
    ),
    targets: [
      VideoTrackingTarget(
        identity: identity,
        anchorTime: ms(0),
        region: TrackingRegion(100, 200, 300, 40),
        viewport: TrackingRegion(0, 0, 1920, 1080),
        path: TrackingPath(
          identity: identity,
          samples: [
            TrackingSample(
              presentationTime: ms(0),
              status: TrackingStatus.valid,
              transform: FrameTransform.identity,
            ),
            TrackingSample(
              presentationTime: ms(40),
              status: TrackingStatus.valid,
              transform: FrameTransform(1.2, 0, 20, 0, 1.2, -10),
            ),
            TrackingSample(
              presentationTime: ms(90),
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
          x: 100,
          y: 200,
          width: 300,
          height: 40,
          svg: '<svg xmlns="http://www.w3.org/2000/svg" width="300" height="40"><path d="M0 30Q150 0 300 30" fill="none" stroke="blue" stroke-width="4"/></svg>',
        ),
        timing: AnnotationTiming(
          start: ms(40),
          drawDuration: ms(500),
          hold: ms(400),
          exitDuration: ms(300),
        ),
      ),
    ],
  );
}

void main() {
  test(
    'custom drawing hand is prepared once for both preview and export',
    () async {
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawRect(
        const ui.Rect.fromLTWH(0, 0, 8, 8),
        ui.Paint()..color = const ui.Color(0xff123456),
      );
      final picture = recorder.endRecording();
      final image = await picture.toImage(8, 8);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      picture.dispose();
      final encoded = base64Encode(bytes!.buffer.asUint8List());
      final store = ArtworkStore();
      addTearDown(store.dispose);
      final original = fixture();
      final document = original.copyWith(
        drawingSettings: original.drawingSettings.copyWith(
          hand: 5,
          customHand: encoded,
        ),
      );
      final plan = await VideoInkPlan.prepare(document, store);
      final cached = store.customHands[encoded];
      expect(cached, isNotNull);
      await VideoInkPlan.prepare(document, store, previous: plan);
      expect(store.customHands[encoded], same(cached));
      expect(store.customHands.length, 1);
    },
  );

  TestWidgetsFlutterBinding.ensureInitialized();
  test('large warm preparation yields for cancellation; reveal styles follow SVG content', () async {
    final store = ArtworkStore();
    addTearDown(store.dispose);
    const blue =
        '<svg xmlns="http://www.w3.org/2000/svg" width="100" height="100" data-mbsketch-reveal="centerline"><path d="M0 0L100 100" fill="none" stroke="#1565c0" stroke-width="2"/></svg>';
    final original = fixture();
    VideoAnnotation mark(int index, {String svg = blue}) => VideoAnnotation(
      graphic: Graphic(id: 'mark-$index', x: index.toDouble(), svg: svg),
      timing: AnnotationTiming(start: ms(index), drawDuration: ms(1)),
    );
    final document = original.copyWith(
      annotations: [for (var i = 0; i < 100; i++) mark(i)],
    );
    final plan = await VideoInkPlan.prepare(document, store);
    expect(plan.ink.length, 100);
    expect(
      plan.ink.map((i) => i.annotation.id),
      document.annotations.map((a) => a.id),
    );
    expect(
      plan.ink.every(
        (i) =>
            identical(i.plan.centerlineInk, plan.ink.first.plan.centerlineInk),
      ),
      isTrue,
    );
    final changed = await VideoInkPlan.prepare(
      document.copyWith(
        annotations: [
          mark(0, svg: blue.replaceFirst('#1565c0', '#ff0000')),
          ...document.annotations.skip(1),
        ],
      ),
      store,
      previous: plan,
    );
    expect(changed.ink.first.plan.centerlineInk!.color.toARGB32(), 0xffff0000);
    expect(changed.ink[1], same(plan.ink[1]));
    expect(plan.ink.first.plan.centerlineInk!.color.toARGB32(), 0xff1565c0);

    var current = true;
    Timer.run(() => current = false);
    await expectLater(
      VideoInkPlan.prepare(
        document,
        store,
        previous: plan,
        isCurrent: () => current,
      ),
      throwsA(isA<PlanBuildCancelled>()),
    );
    expect(plan.ink.length, 100);
  });
  test('source pixels normalize once; VFR drawing clock and tracking PTS remain separate', () async {
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final document = fixture();
    final prepared = await VideoInkPlan.prepare(document, store);
    final ink = prepared.ink.single;
    expect(ink.plan.graphic.x, 50);
    expect(ink.plan.graphic.y, 100);
    expect(ink.plan.graphic.width, 150);
    expect(document.annotations.single.graphic.width, 300);
    expect(ink.plan.start, .04);
    expect(ink.plan.duration, .5);
    expect(ink.plan.progress(.29), closeTo(.5, 1e-10));
    expect(ink.plan.exit!.start, closeTo(.94, 1e-10));
    final transform = ink.transformAtFrame(ms(40), 'video')!;
    expect(prepared.coordinates.canvasTransform(transform).map(50, 100), (
      x: 70.0,
      y: 115.0,
    ));
    expect(ink.transformAtFrame(ms(90), 'video'), isNull);
    expect(ink.transformAtFrame(ms(70), 'video'), isNull);
    expect(ink.transformAtFrame(ms(40), 'changed-video'), isNull);
  });
  test('audio and target edits reuse compiled immutable ink; stale preparation cancels', () async {
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final document = fixture();
    final initial = await VideoInkPlan.prepare(document, store);
    final audioEdit = await VideoInkPlan.prepare(
      document.copyWith(originalAudioVolume: .4),
      store,
      previous: initial,
    );
    expect(identical(audioEdit.ink.single, initial.ink.single), isTrue);
    final target = document.targets.single;
    final correction = target.withPath(
      target.path!.withManualSample(
        TrackingSample(
          presentationTime: ms(40),
          status: TrackingStatus.valid,
          origin: TrackingSampleOrigin.manual,
          transform: FrameTransform(1, 0, 45, 0, 1, 0),
        ),
      ),
    );
    final corrected = await VideoInkPlan.prepare(
      document.copyWith(targets: [correction]),
      store,
      previous: initial,
    );
    expect(
      identical(corrected.ink.single.plan, initial.ink.single.plan),
      isTrue,
    );
    expect(corrected.ink.single.transformAtFrame(ms(40), 'video')!.tx, 45);
    await expectLater(
      VideoInkPlan.prepare(document, store, isCurrent: () => false),
      throwsA(isA<PlanBuildCancelled>()),
    );
    expect(initial.ink.single.transformAtFrame(ms(40), 'video')!.tx, 20);
  });
}
