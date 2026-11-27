// Private native qualification entrypoint, never selected by production main.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:mbsketch/features/video_annotation/application/video_export_operation.dart';
import 'package:mbsketch/features/video_annotation/application/video_drawing_audio_windows.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/native_video_inspector.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/native_video_frame_decoder.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/native_video_mp4_encoder.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/native_video_tools.dart';
import 'package:mbsketch/domain/project.dart';
import 'package:mbsketch/features/video_annotation/application/video_audio_plan.dart';
import 'package:mbsketch/features/video_annotation/application/video_audio_mixer.dart';
import 'package:mbsketch/features/video_annotation/application/video_media_session.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/native_video_audio_mixer.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/video_document_codec.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/video_portable_store.dart';
import 'package:mbsketch/engine/artwork.dart';
import 'package:mbsketch/engine/renderer.dart';
import 'package:mbsketch/features/drawing/drawing_geometry.dart';
import 'package:mbsketch/features/drawing/drawing_stroke.dart';
import 'package:mbsketch/features/video_annotation/application/video_ink_cubit.dart';
import 'package:mbsketch/features/video_annotation/application/video_ink_renderer.dart';
import 'package:mbsketch/features/video_annotation/application/tracking_engine.dart';
import 'package:mbsketch/features/video_annotation/domain/annotation_timing.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking_path.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking_region.dart';
import 'package:mbsketch/features/video_annotation/domain/video_annotation_document.dart';
import 'package:mbsketch/features/video_annotation/domain/video_tracking_target.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/native_tracking_result.dart';
import 'package:mbsketch/features/video_annotation/presentation/video_ink_viewport.dart';

import 'package:mbsketch/features/video_annotation/application/video_playback.dart';
import 'package:mbsketch/features/video_annotation/application/video_playback_cubit.dart';
import 'package:mbsketch/features/video_annotation/domain/video_source.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/native_video_playback.dart';

final boundary = GlobalKey();
final status = ValueNotifier<String>('Preparing native texture probe');
final player = NativeVideoPlayback();
final audioEvidence = <String, Object?>{};
final media = VideoMediaSession(player: player, mixer: ProbeMixer());
final playback = media.playback;
final artwork = ArtworkStore();
final ink = VideoInkCubit(artwork);
final renderer = VideoInkRenderer(DoodleRenderer(artwork));
final showViewport = ValueNotifier<bool>(true);
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 960,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ValueListenableBuilder(
                  valueListenable: status,
                  builder: (_, value, _) => Text(value),
                ),
                RepaintBoundary(
                  key: boundary,
                  child: ValueListenableBuilder(
                    valueListenable: showViewport,
                    builder: (_, visible, _) => visible
                        ? VideoInkViewport(
                            playback: playback,
                            ink: ink,
                            renderer: renderer,
                          )
                        : const SizedBox(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  unawaited(probe());
}

Future<void> probe() async {
  final report = <String, Object?>{};
  final output = Directory('${Directory.systemTemp.path}/video-native-probe');
  await output.create(recursive: true);
  try {
    final resources = Directory(
      '${File(Platform.resolvedExecutable).parent.path}/../Resources',
    );
    final data = jsonDecode(
      await File('${resources.path}/probe-metadata.json').readAsString(),
    ) as Map<String, dynamic>;
    final source = VideoSource(
      path: '${resources.path}/probe.mov',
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
    final request = TrackingRequest(
      identity: identity,
      start: Duration.zero,
      end: source.duration,
    );
    final path = decodeNativeTrackingResult(
      jsonDecode(
        await File('${resources.path}/probe-tracking.json').readAsString(),
      ),
      request,
    );
    final document = VideoAnnotationDocument(
      id: 'native-ink-proof',
      title: 'Native tracked ink proof',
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
        VideoAnnotation(
          targetId: identity.targetId,
          graphic: DrawingGeometry.graphic(
            DrawingStroke(
              tool: DrawingTool.singleUnderline,
              style: const DrawingStyle(color: 0xffff9800, width: 4),
              points: const [ui.Offset(160, 653), ui.Offset(890, 665)],
            ),
            name: 'moving-hand-proof',
          ).copyWith(id: 'moving-hand-proof'),
          timing: AnnotationTiming(
            start: const Duration(milliseconds: 16300),
            drawDuration: const Duration(milliseconds: 1800),
          ),
        ),
      ],
    );
    await artwork.loadHands();
    await ink.prepare(document);
    if (ink.state.error != null) {
      throw StateError('Ink preparation failed: ${ink.state.error}');
    }
    var activeDocument = document;
    final audioFixture = File('${resources.path}/probe-audio.wav');
    if (await audioFixture.exists()) {
      activeDocument = document.copyWith(
        audio: [
          VideoAudioPlacement(
            id: 'native-mix-proof',
            clip: AudioClip(
              name: 'controlled audio',
              data: base64Encode(await audioFixture.readAsBytes()),
              trimStart: 1,
              trimEnd: 3,
              volume: .5,
            ),
            start: const Duration(seconds: 1),
            sourceDuration: const Duration(seconds: 30),
          ),
        ],
      );
    }
    final pencil = await rootBundle.load('assets/sounds/writing_pencil.wav');
    activeDocument = activeDocument.copyWith(
      audio: [
        ...activeDocument.audio,
        VideoAudioPlacement(
          id: 'drawing-audio-proof',
          clip: AudioClip(
            name: 'drawing audio',
            data: base64Encode(
              pencil.buffer.asUint8List(
                pencil.offsetInBytes,
                pencil.lengthInBytes,
              ),
            ),
            volume: .3,
            drawingOnly: true,
          ),
          start: Duration.zero,
          sourceDuration: const Duration(microseconds: 11989375),
        ),
        VideoAudioPlacement(
          id: 'moving-drawing-audio-proof',
          clip: AudioClip(
            name: 'drawing audio',
            data: base64Encode(
              pencil.buffer.asUint8List(
                pencil.offsetInBytes,
                pencil.lengthInBytes,
              ),
            ),
            volume: .3,
            drawingOnly: true,
            trimEnd: 1.8,
          ),
          start: const Duration(milliseconds: 16300),
          sourceDuration: const Duration(microseconds: 11989375),
        ),
      ],
    );
    await media.update(
      activeDocument,
      drawingWindows: videoDrawingAudioWindows(ink.state.plan!),
    );
    if (media.state.phase != VideoMediaPhase.ready) {
      throw StateError('Owned media session failed: ${media.state.error}');
    }
    await player.setVolume(0);
    report.addAll(audioEvidence);
    report['nativeAudioAttached'] = activeDocument.audio.isNotEmpty;
    final portable = VideoPortableStore();
    final saved = '${output.path}/portable';
    final moved = '${output.path}/portable-moved';
    await portable.save(saved, VideoDocumentFile(activeDocument));
    await Directory(saved).rename(moved);
    final reopened = await portable.open(moved);
    if (reopened.document.id != document.id ||
        reopened.document.source.fingerprint != source.fingerprint ||
        reopened.document.targets.single.path!.samples.length !=
            path.samples.length ||
        jsonEncode(reopened.document.annotations.map((a) => a.id).toList()) !=
            jsonEncode(activeDocument.annotations.map((a) => a.id).toList()) ||
        reopened.document.audio.length != activeDocument.audio.length ||
        (activeDocument.audio.isNotEmpty &&
            jsonEncode(
                  reopened.document.audio.map((a) => a.clip.data).toList(),
                ) !=
                jsonEncode(
                  activeDocument.audio.map((a) => a.clip.data).toList(),
                ))) {
      throw StateError('Portable native save/reopen changed annotation data.');
    }
    report['nativePortableMovedReopen'] = true;
    if (playback.state.phase != VideoPlaybackPhase.paused) {
      throw StateError('Native prepare failed: ${playback.state.error}');
    }
    final seeks = <Map<String, Object>>[];
    for (final index in [
      0,
      source.frameTimes.length ~/ 2,
      source.frameTimes.length - 1,
      source.frameTimes.length ~/ 4,
      0,
    ]) {
      final watch = Stopwatch()..start();
      await playback.seekTo(source.frameTimes[index]);
      if (playback.state.frame?.presentationTime != source.frameTimes[index] ||
          playback.state.phase != VideoPlaybackPhase.paused) {
        throw StateError('Native seek mismatch: ${playback.state.error}');
      }
      seeks.add({
        'requestedUs': source.frameTimes[index].inMicroseconds,
        'displayedUs': playback.state.frame!.presentationTime.inMicroseconds,
        'latencyUs': watch.elapsedMicroseconds,
      });
    }
    final captures = <Map<String, Object?>>[];
    for (final position in [900000, 2200000, 18000000, 25000000]) {
      await playback.seekTo(Duration(microseconds: position));
      await WidgetsBinding.instance.endOfFrame;
      final frame = playback.state.frame!;
      final transform = ink.state.plan!.ink.first.transformAtFrame(
        frame.presentationTime,
        source.fingerprint,
      );
      captures.add({
        'requestedUs': position,
        'frameUs': frame.presentationTime.inMicroseconds,
        'clockUs': frame.clockTime.inMicroseconds,
        'transform': transform == null
            ? null
            : [
                transform.a,
                transform.b,
                transform.tx,
                transform.c,
                transform.d,
                transform.ty,
              ],
      });
      final capture =
          await (boundary.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary)
              .toImage(pixelRatio: 1);
      try {
        await File('${output.path}/tracked-ink-$position.png').writeAsBytes(
          (await capture.toByteData(format: ui.ImageByteFormat.png))!.buffer
              .asUint8List(),
        );
      } finally {
        capture.dispose();
      }
    }
    report["captures"] = captures;
    await playback.seekTo(Duration.zero);
    await Future<void>.delayed(const Duration(milliseconds: 150));
    final image =
        await (boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary)
            .toImage(pixelRatio: 1);
    try {
      final rgba = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
          .buffer
          .asUint8List();
      var colored = 0;
      for (var offset = 0; offset < rgba.length; offset += 4) {
        if (rgba[offset] != rgba[offset + 1] ||
            rgba[offset + 1] != rgba[offset + 2]) {
          colored++;
        }
      }
      if (colored < 100) {
        throw StateError(
          'Native texture capture contains no colored video pixels.',
        );
      }
      await File('${output.path}/native-texture.png').writeAsBytes(
        (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer
            .asUint8List(),
      );
      report['textureColoredPixels'] = colored;
    } finally {
      image.dispose();
    }
    final frames = <PresentedVideoFrame>[];
    final subscription = playback.stream.listen((state) {
      if (state.phase == VideoPlaybackPhase.playing && state.frame != null) {
        frames.add(state.frame!);
      }
    });
    await playback.play();
    await Future<void>.delayed(const Duration(seconds: 3));
    await playback.pause();
    final afterPause = frames.length;
    await Future<void>.delayed(const Duration(milliseconds: 150));
    if (frames.length != afterPause ||
        frames.length < 20 ||
        playback.state.phase != VideoPlaybackPhase.paused) {
      throw StateError('Pause/frame stream contract failed.');
    }
    await subscription.cancel();
    // Capture the native texture and shared overlay while playback continues.
    // These captures deliberately load readback/PNG encoding, so they qualify
    // alignment only, never frame-time performance.
    final continuous = <Map<String, Object?>>[];
    await playback.seekTo(const Duration(seconds: 2));
    await playback.play();
    while (playback.state.phase == VideoPlaybackPhase.playing &&
        playback.state.position < const Duration(seconds: 28)) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await WidgetsBinding.instance.endOfFrame;
      final before = playback.state.frame;
      if (before == null) continue;
      final capture =
          await (boundary.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary)
              .toImage(pixelRatio: 1);
      try {
        final file = 'continuous-${continuous.length}.png';
        await File('${output.path}/$file').writeAsBytes(
          (await capture.toByteData(format: ui.ImageByteFormat.png))!.buffer
              .asUint8List(),
        );
        continuous.add({
          'file': file,
          'beforeFrameUs': before.presentationTime.inMicroseconds,
          'beforeClockUs': before.clockTime.inMicroseconds,
          'afterFrameUs': playback.state.frame?.presentationTime.inMicroseconds,
        });
      } finally {
        capture.dispose();
      }
    }
    await playback.pause();
    report['continuousCaptures'] = continuous;
    if (frames.any(
      (frame) =>
          source.frameAt(frame.presentationTime) != frame.presentationTime,
    )) {
      throw StateError('Unknown native source frame.');
    }
    final position = playback.state.position;
    await playback.seekTo(source.frameTimes.last);
    await playback.play();
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (playback.state.phase != VideoPlaybackPhase.ended) {
      throw StateError('EOF not delivered.');
    }
    status.value = 'Exporting tracked hand and gated drawing audio';
    final tools = NativeVideoTools(Platform.resolvedExecutable);
    final export = VideoExportOperation(
      document: activeDocument,
      inspector: NativeVideoInspector(executablePath: tools.inspector),
      decoder: NativeVideoFrameDecoder(executablePath: tools.decoder),
      mixer: const NativeVideoAudioMixer(),
      encoder: const NativeVideoMp4Encoder(),
    );
    final encoded = await export.result;
    try {
      await File(encoded.path).copy('${output.path}/tracked-hand-audio.mp4');
      report['trackedHandAudioExportBytes'] = await File(encoded.path).length();
    } finally {
      await encoded.close();
    }
    report.addAll({
      'success': true,
      'sandbox': Platform.environment.containsKey('APP_SANDBOX_CONTAINER_ID'),
      'seeks': seeks,
      'frameEvents': frames.length,
      'uniqueDisplayedFrames': frames
          .map((frame) => frame.presentationTime)
          .toSet()
          .length,
      'positionAfterThreeSecondsUs': position.inMicroseconds,
      'pauseCallbacksStopped': true,
      'endEventDelivered': true,
      'qualification': 'Real sandbox Flutter method/event channels, texture and production MP4 export; player muted. Independent alignment/AAC scoring is required; subjective listening and arbitrary natural targets remain unqualified.',
    });
    status.value = 'Native texture, exact seeks, frame stream and EOF passed';
  } catch (error, stack) {
    report.addAll({'success': false, 'error': '$error', 'stack': '$stack'});
    status.value = 'Native probe failed: $error';
  } finally {
    showViewport.value = false;
    await WidgetsBinding.instance.endOfFrame;
    await media.close();
    await ink.close();
    artwork.dispose();
    await File('${output.path}/validation.json')
        .writeAsString(const JsonEncoder.withIndent('  ').convert(report));
  }
}

// Fixture instrumentation observes actual PCM without owning/deleting its file.
class ProbeMixer implements VideoAudioMixer {
  @override
  VideoAudioMixPreparation prepare(VideoAudioPlan plan) =>
      ProbeMixPreparation(const NativeVideoAudioMixer().prepare(plan));
}

class ProbeMixPreparation implements VideoAudioMixPreparation {
  ProbeMixPreparation(this.operation);
  final VideoAudioMixPreparation operation;
  @override
  Future<PreparedVideoAudio> get result async {
    final prepared = await operation.result;
    try {
      audioEvidence['nativePreparedPcmBytes'] = await File(prepared.path)
          .length();
      return prepared;
    } catch (_) {
      await prepared.close();
      rethrow;
    }
  }

  @override
  void cancel() => operation.cancel();
}
