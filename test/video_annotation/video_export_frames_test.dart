import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/media/export_cancellation.dart';
import 'package:mbsketch/features/video_annotation/application/video_export_frames.dart';
import 'package:mbsketch/features/video_annotation/application/video_export_schedule.dart';
import 'package:mbsketch/features/video_annotation/application/video_frame_decoder.dart';
import 'package:mbsketch/features/video_annotation/application/video_ink_plan.dart';
import 'package:mbsketch/features/video_annotation/application/video_ink_renderer.dart';
import 'package:mbsketch/features/video_annotation/domain/annotation_timing.dart';
import 'package:mbsketch/features/video_annotation/domain/video_annotation_document.dart';
import 'package:mbsketch/features/video_annotation/domain/video_source.dart';
import 'package:mbsketch/features/drawing/domain/drawing_geometry.dart';
import 'package:mbsketch/features/drawing/domain/drawing_stroke.dart';

class Frames implements VideoFrameDecoder, VideoFrameReading {
  int reads = 0, closes = 0;
  Completer<DecodedVideoFrame>? pending;
  final started = Completer<void>();
  @override
  Future<VideoFrameReading> open(VideoSource source) async => this;
  @override
  Future<DecodedVideoFrame> read(SourceFrameTime time) async {
    reads++;
    if (!started.isCompleted) started.complete();
    if (pending != null) return pending!.future;
    return DecodedVideoFrame(
      time: time,
      width: 100,
      height: 100,
      rgba: Uint8List(100 * 100 * 4)..fillRange(0, 100 * 100 * 4, 255),
    );
  }

  @override
  Future<void> close() async {
    closes++;
    if (pending != null && !pending!.isCompleted) {
      pending!.completeError(StateError('cancelled reader'));
    }
  }
}

VideoAnnotationDocument document() => VideoAnnotationDocument(
  id: 'export',
  title: 'export',
  drawingSettings: const ProjectSettings(strokeColor: 0xff1565c0, hand: 4),
  source: VideoSource(
    path: '/video',
    fingerprint: 'fixture',
    width: 100,
    height: 100,
    duration: const Duration(milliseconds: 100),
    frameTimes: [Duration.zero],
  ),
  annotations: [
    VideoAnnotation(
      graphic: DrawingGeometry.graphic(
        DrawingStroke(
          tool: DrawingTool.singleUnderline,
          style: const DrawingStyle(color: 0xff1565c0, width: 2),
          points: [const Offset(10, 30), const Offset(70, 30)],
        ),
        name: 'underline',
      ),
      timing: AnnotationTiming(
        start: Duration.zero,
        drawDuration: const Duration(milliseconds: 60),
      ),
    ),
  ],
);

int bluePixels(Uint8List bytes) {
  var count = 0;
  for (var i = 0; i < bytes.length; i += 4) {
    // The normalized pen can be subpixel at this deliberately small source
    // size. Count blue chroma, including antialiased edges on white.
    if (bytes[i + 2] > bytes[i] + 20 && bytes[i + 2] > bytes[i + 1] + 10) {
      count++;
    }
  }
  return count;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('held source image decodes once while shared ink continues its drawing clock', () async {
    final source = document(), store = ArtworkStore(), decoder = Frames();
    addTearDown(store.dispose);
    final plan = await VideoInkPlan.prepare(source, store);
    final frames = VideoExportFrames(
      decoder: decoder,
      renderer: VideoInkRenderer(DoodleRenderer(store)),
    );
    final output = await frames
        .render(
          schedule: VideoExportSchedule(source.source, VideoRate.standard),
          ink: plan,
          cancellation: ExportCancellation(),
        )
        .toList();
    expect(output.length, 3);
    expect(decoder.reads, 1);
    expect(decoder.closes, 1);
    expect(output.every((bytes) => bytes.length == 100 * 100 * 4), isTrue);
    expect(bluePixels(output.first), 0);
    expect(bluePixels(output[1]), greaterThan(0));
    expect(bluePixels(output.last), greaterThan(bluePixels(output[1])));
    expect(store.isDisposed, isFalse);
  });
  test(
    'cancellation closes a pending reader and never emits a partial frame',
    () async {
      final source = document(),
          store = ArtworkStore(),
          decoder = Frames()..pending = Completer<DecodedVideoFrame>();
      addTearDown(store.dispose);
      final plan = await VideoInkPlan.prepare(source, store);
      final cancellation = ExportCancellation();
      final frames = VideoExportFrames(
        decoder: decoder,
        renderer: VideoInkRenderer(DoodleRenderer(store)),
      );
      final operation = frames
          .render(
            schedule: VideoExportSchedule(source.source, VideoRate.standard),
            ink: plan,
            cancellation: cancellation,
          )
          .toList();
      final failure = expectLater(operation, throwsA(isA<ExportCancelled>()));
      await decoder.started.future;
      cancellation.cancel();
      await failure;
      expect(decoder.closes, 1);
      expect(store.isDisposed, isFalse);
    },
  );
}
