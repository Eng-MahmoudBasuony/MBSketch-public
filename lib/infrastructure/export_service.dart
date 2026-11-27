import 'dart:typed_data';

import '../domain/mp4_encoding.dart';

import 'dart:ui' as ui;

import 'package:archive/archive.dart';

import '../engine/renderer.dart';
import '../engine/timeline.dart';
import '../engine/export_timeline.dart';
import 'video_encoder.dart';
import 'export_cancellation.dart';
export 'export_cancellation.dart';

class ExportService {
  final cancellation = ExportCancellation();
  bool get cancelled => cancellation.cancelled;
  set cancelled(bool value) {
    if (value) cancellation.cancel();
  }

  Stream<Uint8List> rawFrames(
    ProjectPlan plan,
    DoodleRenderer renderer,
    void Function(double) onProgress,
  ) async* {
    final samples = exportSamples(plan);
    final count = samples.length;
    for (var i = 0; i < count; i++) {
      if (cancelled) throw ExportCancelled();
      final image = await renderer.frame(
        plan,
        samples[i].time,
        hideHand: samples[i].hideHand,
        exportSample: samples[i],
      );
      try {
        final bytes = await image.toByteData(
          format: ui.ImageByteFormat.rawStraightRgba,
        );
        yield bytes!.buffer.asUint8List();
      } finally {
        image.dispose();
      }
      onProgress((i + 1) / count);
    }
  }

  Future<Uint8List> mp4(
    ProjectPlan plan,
    DoodleRenderer renderer,
    void Function(double) progress, {
    Mp4Encoding? encoding,
  }) => encodeMp4(
    plan,
    rawFrames(plan, renderer, progress),
    progress,
    cancellation: cancellation,
    encoding: encoding,
  );
  Future<Uint8List> proRes(
    ProjectPlan plan,
    DoodleRenderer renderer,
    void Function(double) progress,
  ) => encodeProRes(
    plan,
    rawFrames(plan, renderer, progress),
    progress,
    cancellation: cancellation,
  );

  Future<Uint8List> pngSequence(
    ProjectPlan plan,
    DoodleRenderer renderer,
    void Function(double) progress,
  ) async {
    final archive = Archive();
    final samples = exportSamples(plan);
    final count = samples.length;
    var totalBytes = 0;
    for (var i = 0; i < count; i++) {
      if (cancelled) throw ExportCancelled();
      final image = await renderer.frame(
        plan,
        samples[i].time,
        hideHand: samples[i].hideHand,
        exportSample: samples[i],
      );
      try {
        final data = (await image.toByteData(format: ui.ImageByteFormat.png))!
            .buffer
            .asUint8List();
        totalBytes += data.length;
        if (totalBytes > 256 * 1024 * 1024) {
          throw StateError(
            'Frame archive exceeds 256 MB. Export a shorter scene or use desktop MP4 export.',
          );
        }
        archive.addFile(
          ArchiveFile(
            'frame_${i.toString().padLeft(6, '0')}.png',
            data.length,
            data,
          ),
        );
      } finally {
        image.dispose();
      }
      progress((i + 1) / count);
    }
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }
}
