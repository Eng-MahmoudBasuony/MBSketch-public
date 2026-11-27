// Private bundled native qualification entrypoint; never production main.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:mbsketch/domain/project.dart';
import 'package:mbsketch/features/drawing/drawing_geometry.dart';
import 'package:mbsketch/features/drawing/drawing_stroke.dart';
import 'package:mbsketch/features/video_annotation/application/tracking_engine.dart';
import 'package:mbsketch/features/video_annotation/application/video_export_operation.dart';
import 'package:mbsketch/features/video_annotation/domain/annotation_timing.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking_path.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking_region.dart';
import 'package:mbsketch/features/video_annotation/domain/video_annotation_document.dart';
import 'package:mbsketch/features/video_annotation/domain/video_source.dart';
import 'package:mbsketch/features/video_annotation/domain/video_tracking_target.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/native_tracking_result.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/native_video_audio_mixer.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/native_video_frame_decoder.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/native_video_inspector.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/native_video_mp4_encoder.dart';

final progress = ValueNotifier<String>('Preparing actual sandbox export');
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: ValueListenableBuilder(
            valueListenable: progress,
            builder: (_, value, _) => Text(value),
          ),
        ),
      ),
    ),
  );
  WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(probe()));
}

Future<void> probe() async {
  final output = Directory('${Directory.systemTemp.path}/video-native-probe');
  await output.create(recursive: true);
  final report = <String, Object?>{};
  final watch = Stopwatch()..start();
  try {
    final contents = File(Platform.resolvedExecutable).parent.parent.path;
    final resources = '$contents/Resources';
    final data = jsonDecode(
      await File('$resources/probe-metadata.json').readAsString(),
    ) as Map<String, dynamic>;
    final source = VideoSource(
      path: '$resources/probe.mov',
      fingerprint: data['fingerprint'],
      width: data['width'],
      height: data['height'],
      duration: Duration(microseconds: data['durationUs']),
      firstPresentationTime: Duration(microseconds: data['originUs']),
      hasAudio: data['hasAudio'],
      frameTimes: (data['frameTimesUs'] as List).map(
        (v) => Duration(microseconds: v),
      ),
      frameTicks: (data['frameTicks'] as List).map(
        (v) => SourceFrameTime(v[0], v[1]),
      ),
    );
    final identity = TrackingIdentity(
      videoFingerprint: source.fingerprint,
      targetId: 'proof-target',
      targetRevision: 0,
    );
    final path = decodeNativeTrackingResult(
      jsonDecode(await File('$resources/probe-tracking.json').readAsString()),
      TrackingRequest(
        identity: identity,
        start: Duration.zero,
        end: source.duration,
      ),
    );
    final audio = File('$resources/probe-audio.wav');
    final document = VideoAnnotationDocument(
      id: 'native-export-proof',
      title: 'Actual tracked ink and audio export',
      source: source,
      targets: [
        VideoTrackingTarget(
          identity: identity,
          anchorTime: Duration.zero,
          region: TrackingRegion(160, 593, 730, 35),
          viewport: TrackingRegion(0, 85, 1182, 875),
          path: path,
        ),
      ],
      annotations: [
        VideoAnnotation(
          targetId: identity.targetId,
          graphic: DrawingGeometry.graphic(
            DrawingStroke(
              tool: DrawingTool.singleUnderline,
              style: const DrawingStyle(color: 0xff42c875, width: 4),
              points: const [ui.Offset(160, 632), ui.Offset(890, 644)],
            ),
            name: 'proof-underline',
          ),
          timing: AnnotationTiming(
            start: const Duration(milliseconds: 400),
            drawDuration: const Duration(milliseconds: 1500),
          ),
        ),
      ],
      audio: await audio.exists()
          ? [
              VideoAudioPlacement(
                id: 'proof-voice',
                clip: AudioClip(
                  name: 'controlled audio',
                  data: base64Encode(await audio.readAsBytes()),
                  trimStart: 1,
                  trimEnd: 3,
                  volume: .5,
                ),
                start: const Duration(seconds: 1),
                sourceDuration: const Duration(seconds: 30),
              ),
            ]
          : [],
    );
    final operation = VideoExportOperation(
      document: document,
      inspector: NativeVideoInspector(
        executablePath: '$contents/Helpers/video-source-inspector',
      ),
      decoder: NativeVideoFrameDecoder(
        executablePath: '$contents/Helpers/video-frame-reader',
      ),
      mixer: const NativeVideoAudioMixer(),
      encoder: const NativeVideoMp4Encoder(),
      onProgress: (completed, total) {
        if (completed % 30 == 0 || completed == total) {
          progress.value = 'Encoding $completed / $total';
        }
      },
    );
    final result = await operation.result;
    try {
      final copied = await File(result.path).copy('${output.path}/output.mp4');
      report.addAll({
        'success': true,
        'encodedBytes': await copied.length(),
        'elapsedMs': watch.elapsedMilliseconds,
        'sourceFingerprint': source.fingerprint,
        'durationUs': source.duration.inMicroseconds,
        'sourceWidth': source.width,
        'sourceHeight': source.height,
        'addedAudio': document.audio.isNotEmpty,
        'sandbox': Platform.environment['APP_SANDBOX_CONTAINER_ID'] != null,
      });
    } finally {
      await result.close();
    }
  } catch (error, stack) {
    report.addAll({
      'success': false,
      'error': '$error',
      'stack': '$stack',
      'elapsedMs': watch.elapsedMilliseconds,
    });
  }
  await File('${output.path}/validation.json')
      .writeAsString(jsonEncode(report), flush: true);
  progress.value = report['success'] == true
      ? 'Actual MP4 exported'
      : 'Export failed: ${report['error']}';
}
