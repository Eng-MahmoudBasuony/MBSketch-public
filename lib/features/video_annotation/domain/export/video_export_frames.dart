import 'dart:typed_data';
import 'dart:ui' as ui;

import '../../../../core/media/export_cancellation.dart';
import '../contracts/video_frame_decoder.dart';
import '../video_ink_plan.dart';
import '../video_ink_renderer.dart';
import 'video_export_schedule.dart';

/// Sequential shared-renderer composition. Only one source image is retained;
/// held VFR frames reuse it. The caller owns the frozen ink plan/artwork lifetime
/// and consumes the stream with backpressure. Cancellation closes the owned
/// decoder even when a source-frame read is pending.
class VideoExportFrames {
  const VideoExportFrames({required this.decoder, required this.renderer});
  final VideoFrameDecoder decoder;
  final VideoInkRenderer renderer;

  Stream<Uint8List> render({
    required VideoExportSchedule schedule,
    required VideoInkPlan ink,
    required ExportCancellation cancellation,
    void Function(int completed, int total)? onProgress,
  }) async* {
    if (!identical(schedule.source, ink.document.source)) {
      throw ArgumentError('Export schedule and ink source differ.');
    }
    if (ink.document.annotationConflicts.isNotEmpty ||
        ink.document.incompatibleTargets.isNotEmpty) {
      throw StateError('Review annotation conflicts before export.');
    }
    cancellation.check();
    final reader = await decoder.open(schedule.source);
    Future<void>? closing;
    final removeCancellation = cancellation.listen(() {
      closing ??= reader.close();
      // Observe now and await the original future in finally, preserving any
      // teardown error without an unhandled asynchronous cancellation error.
      closing!.ignore();
    });
    ui.Image? sourceImage;
    DecodedVideoFrame? decoded;
    try {
      final source = schedule.source;
      final size = ui.Size(source.width.toDouble(), source.height.toDouble());
      final sourcePaint = ui.Paint();
      for (var index = 0; index < schedule.frameCount; index++) {
        cancellation.check();
        final sample = schedule.sample(index);
        if (decoded?.time != sample.sourceFrame) {
          final next = await reader.read(sample.sourceFrame);
          cancellation.check();
          final image = await _image(next);
          sourceImage?.dispose();
          sourceImage = image;
          decoded = next;
          cancellation.check();
        }
        final recorder = ui.PictureRecorder();
        ui.Picture? picture;
        ui.Image? output;
        try {
          final canvas = ui.Canvas(recorder);
          canvas.drawImage(sourceImage!, ui.Offset.zero, sourcePaint);
          renderer.paint(
            canvas,
            size,
            ink,
            displayedFrame: Duration(
              microseconds:
                  sample.sourceFrame.microseconds -
                  source.firstPresentationTime.inMicroseconds,
            ),
            clockTime: sample.clockTime,
            usePreviewCache: false,
          );
          picture = recorder.endRecording();
          output = await picture.toImage(source.width, source.height);
          cancellation.check();
          final bytes = await output.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          );
          cancellation.check();
          if (bytes == null) {
            throw StateError('Export frame could not be read.');
          }
          yield bytes.buffer.asUint8List(
            bytes.offsetInBytes,
            bytes.lengthInBytes,
          );
          onProgress?.call(index + 1, schedule.frameCount);
        } finally {
          output?.dispose();
          picture?.dispose();
          if (recorder.isRecording) recorder.endRecording().dispose();
        }
      }
    } catch (_) {
      cancellation.check();
      rethrow;
    } finally {
      removeCancellation();
      sourceImage?.dispose();
      await (closing ??= reader.close());
    }
  }

  static Future<ui.Image> _image(DecodedVideoFrame frame) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(frame.rgba);
    ui.ImageDescriptor? descriptor;
    ui.Codec? codec;
    try {
      descriptor = ui.ImageDescriptor.raw(
        buffer,
        width: frame.width,
        height: frame.height,
        pixelFormat: ui.PixelFormat.rgba8888,
      );
      codec = await descriptor.instantiateCodec();
      return (await codec.getNextFrame()).image;
    } finally {
      codec?.dispose();
      descriptor?.dispose();
      buffer.dispose();
    }
  }
}
