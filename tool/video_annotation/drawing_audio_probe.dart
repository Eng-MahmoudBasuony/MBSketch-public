// Private real-asset/native-mixer proof; never a production entry point.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/video_annotation/domain/contracts/tracking_engine.dart';
import 'package:mbsketch/features/video_annotation/domain/audio/video_audio_mixer.dart';
import 'package:mbsketch/features/video_annotation/domain/audio/video_audio_plan.dart';
import 'package:mbsketch/features/video_annotation/domain/video_media_session.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_workspace_session.dart';
import 'package:mbsketch/features/video_annotation/domain/annotation_timing.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking_path.dart';
import 'package:mbsketch/features/video_annotation/domain/tracking_region.dart';
import 'package:mbsketch/features/video_annotation/domain/video_annotation_document.dart';
import 'package:mbsketch/features/video_annotation/domain/video_source.dart';
import 'package:mbsketch/features/video_annotation/domain/video_tracking_target.dart';
import 'package:mbsketch/features/video_annotation/data/native_tracking_result.dart';
import 'package:mbsketch/features/video_annotation/data/native_video_audio_mixer.dart';
import 'package:mbsketch/features/video_annotation/data/native_video_playback.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_workspace_view.dart';

final active = ValueNotifier<VideoWorkspaceSession?>(null);
final resultLabel = ValueNotifier<String>('Preparing drawing audio proof');

class RecordingMixer implements VideoAudioMixer {
  RecordingMixer(this.output, this.report);
  final Directory output;
  final Map<String, Object?> report;
  @override
  VideoAudioMixPreparation prepare(VideoAudioPlan plan) => RecordingPreparation(
    const NativeVideoAudioMixer().prepare(plan),
    output,
    report,
    plan,
  );
}

class RecordingPreparation implements VideoAudioMixPreparation {
  RecordingPreparation(this.owner, this.output, this.report, this.plan) {
    result = capture();
  }
  final VideoAudioMixPreparation owner;
  final Directory output;
  final Map<String, Object?> report;
  final VideoAudioPlan plan;
  @override
  late final Future<PreparedVideoAudio> result;
  Future<PreparedVideoAudio> capture() async {
    final prepared = await owner.result;
    try {
      final mixes =
          report.putIfAbsent('mixes', () => <Object?>[]) as List<Object?>;
      final filename = mixes.isEmpty
          ? 'pencil-mix.wav'
          : 'pencil-mix-${mixes.length + 1}.wav';
      final copy = await File(prepared.path).copy('${output.path}/$filename');
      report['pcmBytes'] = await copy.length();
      report['drawingWindows'] = [
        for (final input in plan.inputs)
          if (input.region.clip.drawingOnly)
            {
              'start': input.region.start,
              'duration': input.region.duration,
              'windows': [
                for (final window in input.region.drawingWindows!)
                  [window.$1, window.$2],
              ],
            },
      ];
      mixes.add({'file': filename, 'drawingWindows': report['drawingWindows']});
      return prepared;
    } catch (_) {
      await prepared.close();
      rethrow;
    }
  }

  @override
  void cancel() => owner.cancel();
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MaterialApp(
      home: Scaffold(
        body: Column(
          children: [
            ValueListenableBuilder(
              valueListenable: resultLabel,
              builder: (_, label, _) => Text(label),
            ),
            Expanded(
              child: ValueListenableBuilder(
                valueListenable: active,
                builder: (_, session, _) => session == null
                    ? const SizedBox()
                    : VideoWorkspaceView(
                        session: session,
                        drawDuration: const Duration(seconds: 1),
                        annotationName: 'Proof',
                      ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  unawaited(probe());
}

Future<void> probe() async {
  final report = <String, Object?>{
    'qualification': 'Signed private macOS, real pencil asset and shipping FFmpegKit/AVPlayer pipeline, muted. PCM inspection is not listener or full audiovisual sync acceptance.',
  };
  final output = Directory('${Directory.systemTemp.path}/video-native-probe');
  await output.create(recursive: true);
  VideoWorkspaceSession? session;
  try {
    final resources =
        '${File(Platform.resolvedExecutable).parent.path}/../Resources';
    final metadata = jsonDecode(
      await File('$resources/probe-metadata.json').readAsString(),
    ) as Map<String, dynamic>;
    final source = VideoSource(
      path: '$resources/probe.mov',
      fingerprint: metadata['fingerprint'],
      width: metadata['width'],
      height: metadata['height'],
      hasAudio: metadata['hasAudio'],
      duration: Duration(microseconds: metadata['durationUs']),
      firstPresentationTime: Duration(microseconds: metadata['originUs']),
      frameTimes: (metadata['frameTimesUs'] as List).map(
        (t) => Duration(microseconds: t),
      ),
      frameTicks: (metadata['frameTicks'] as List).map(
        (t) => SourceFrameTime(t[0], t[1]),
      ),
    );
    final identity = TrackingIdentity(
      videoFingerprint: source.fingerprint,
      targetId: 'proof-target',
      targetRevision: 0,
    );
    final tracking = decodeNativeTrackingResult(
      jsonDecode(await File('$resources/probe-tracking.json').readAsString()),
      TrackingRequest(
        identity: identity,
        start: Duration.zero,
        end: source.duration,
      ),
    );
    final document = VideoAnnotationDocument(
      id: 'drawing-audio-proof',
      title: 'Drawing audio proof',
      source: source,
      originalAudioVolume: 0,
      targets: [
        VideoTrackingTarget(
          identity: identity,
          anchorTime: Duration.zero,
          region: TrackingRegion(160, 593, 730, 35),
          viewport: TrackingRegion(0, 85, 1182, 875),
          path: tracking,
        ),
      ],
      annotations: [
        VideoAnnotation(
          targetId: identity.targetId,
          graphic: Graphic(
            id: 'underline',
            x: 160,
            y: 600,
            width: 730,
            height: 10,
            svg: '<svg xmlns="http://www.w3.org/2000/svg" width="730" height="10" data-mbsketch-reveal="centerline"><path d="M0 5L730 5" fill="none" stroke="#1565c0" stroke-width="4"/></svg>',
          ),
          timing: AnnotationTiming(
            start: const Duration(milliseconds: 500),
            drawDuration: const Duration(seconds: 9),
          ),
        ),
      ],
      audio: [
        VideoAudioPlacement(
          id: 'pencil',
          start: Duration.zero,
          // Verified duration of the copied approved writing_pencil.wav fixture.
          sourceDuration: const Duration(microseconds: 11989375),
          clip: AudioClip(
            name: 'pencil',
            data: base64Encode(
              await File('$resources/probe-audio.wav').readAsBytes(),
            ),
            volume: .18,
            trimEnd: 10,
            drawingOnly: true,
          ),
        ),
      ],
    );
    session = VideoWorkspaceSession(
      document: document,
      player: NativeVideoPlayback(),
      mixer: RecordingMixer(output, report),
    );
    active.value = session;
    await session.ready;
    if (session.media.state.error != null) throw session.media.state.error!;
    await session.media.player.setVolume(0);
    await session.media.playback.play();
    await Future<void>.delayed(const Duration(seconds: 3));
    await session.media.playback.pause();
    // Authored loss tests native gating/history, not tracker detection accuracy.
    final lost = TrackingPath(
      identity: identity,
      samples: [
        for (final sample in tracking.samples)
          if (sample.presentationTime >= const Duration(milliseconds: 2500) &&
              sample.presentationTime < const Duration(milliseconds: 3500))
            TrackingSample(
              presentationTime: sample.presentationTime,
              status: TrackingStatus.lost,
              origin: TrackingSampleOrigin.manual,
            )
          else
            sample,
      ],
    );
    final lossReady = session.media.stream
        .firstWhere(
          (state) =>
              state.phase == VideoMediaPhase.ready ||
              state.phase == VideoMediaPhase.failed,
        )
        .timeout(const Duration(seconds: 15));
    if (!session.document.applyTracking(lost)) {
      throw StateError('Loss edit was not committed.');
    }
    await lossReady;
    if (session.media.state.error != null) throw session.media.state.error!;
    report['lossQualification'] = 'Manual authored lost interval 2.5–3.5s; not automatic tracker accuracy.';
    final undoReady = session.media.stream
        .firstWhere(
          (state) =>
              state.phase == VideoMediaPhase.ready ||
              state.phase == VideoMediaPhase.failed,
        )
        .timeout(const Duration(seconds: 15));
    session.document.undo();
    await undoReady;
    if (session.media.state.error != null) throw session.media.state.error!;
    report['undoRestoredTracking'] = identical(
      session.document.state.document.targets.single.path,
      tracking,
    );
    report['success'] = true;
    report['pausedClockUs'] =
        session.media.playback.state.position.inMicroseconds;
  } catch (error, stack) {
    report.addAll({'success': false, 'error': '$error', 'stack': '$stack'});
  } finally {
    active.value = null;
    await WidgetsBinding.instance.endOfFrame;
    try {
      await session?.close();
      report['routeReleased'] = true;
    } catch (error) {
      report.addAll({'success': false, 'closeError': '$error'});
    }
    await File('${output.path}/validation.json')
        .writeAsString(jsonEncode(report));
    resultLabel.value = jsonEncode(report);
  }
}
