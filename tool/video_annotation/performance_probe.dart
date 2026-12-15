// Private matched-workload probe. Never selected by production main.dart.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/video_annotation/domain/sessions/video_playback_cubit.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_workspace_session.dart';
import 'package:mbsketch/features/video_annotation/domain/annotation_timing.dart';
import 'package:mbsketch/features/video_annotation/domain/video_annotation_document.dart';
import 'package:mbsketch/features/video_annotation/domain/video_source.dart';
import 'package:mbsketch/features/video_annotation/data/native_video_audio_mixer.dart';
import 'package:mbsketch/features/video_annotation/data/native_video_playback.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_workspace_view.dart';

const annotationCount = 100;
const pathSegments = 256;
const sampleSeconds = int.fromEnvironment(
  'VIDEO_PERFORMANCE_SECONDS',
  defaultValue: 5,
);
// Release engine timings are batched approximately once a second. Waiting
// only 200 ms loses the tail of a workload and can miss preparation entirely.
const timingDeliveryWait = Duration(milliseconds: 1200);
final active = ValueNotifier<VideoWorkspaceSession?>(null);
final label = ValueNotifier<String>('Preparing matched native workloads');

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MaterialApp(
      home: Scaffold(
        body: Column(
          children: [
            ValueListenableBuilder(
              valueListenable: label,
              builder: (_, value, _) => Text(value),
            ),
            Expanded(
              child: ValueListenableBuilder(
                valueListenable: active,
                builder: (_, session, _) => session == null
                    ? const SizedBox()
                    : VideoWorkspaceView(
                        session: session,
                        drawDuration: const Duration(seconds: 1),
                        annotationName: 'Probe',
                      ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  unawaited(runProbe());
}

Future<void> waitFor(bool Function() ready) async {
  final deadline = DateTime.now().add(const Duration(seconds: 30));
  while (!ready()) {
    if (DateTime.now().isAfter(deadline)) {
      throw TimeoutException('Probe readiness');
    }
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

Map<String, Object> distribution(Iterable<int> samples) {
  final sorted = samples.toList()..sort();
  if (sorted.isEmpty) throw StateError('No measured samples');
  int percentile(double p) => sorted[((sorted.length - 1) * p).ceil()];
  return {
    'count': sorted.length,
    'p50Us': percentile(.5),
    'p95Us': percentile(.95),
    'p99Us': percentile(.99),
    'maxUs': sorted.last,
    'above8333Us': sorted.where((x) => x > 8333).length,
    'above16667Us': sorted.where((x) => x > 16667).length,
  };
}

VideoAnnotationDocument workload(VideoSource source, int count) {
  // Controlled detailed SVG shared across elements. Geometry differs, but
  // artwork compilation can be reused just as repeated library assets are.
  final path = StringBuffer('M0 50');
  for (var i = 1; i <= pathSegments; i++) {
    path.write('L${i * 100 / pathSegments} ${50 + 35 * math.sin(i / 7)}');
  }
  final svg =
      '<svg xmlns="http://www.w3.org/2000/svg" width="100" height="100" viewBox="0 0 100 100">'
      '<path d="$path" fill="none" stroke="#1565c0" stroke-width="2"/></svg>';
  return VideoAnnotationDocument(
    id: 'performance-probe',
    title: 'Native matched workload',
    source: source,
    originalAudioVolume: 0,
    annotations: [
      for (var i = 0; i < count; i++)
        VideoAnnotation(
          graphic: Graphic(
            id: 'probe-$i',
            name: 'Detailed mark $i',
            svg: svg,
            x: (i % 10) * source.width / 10,
            y: (i ~/ 10) * source.height / 10,
            width: source.width / 10,
            height: source.height / 10,
          ),
          timing: AnnotationTiming(
            start: Duration(microseconds: i * 20000),
            drawDuration: const Duration(milliseconds: 20),
          ),
        ),
    ],
  );
}

Future<Map<String, Object?>> measure(
  VideoWorkspaceSession session,
  String name,
) async {
  final startEpochMs = DateTime.now().millisecondsSinceEpoch;
  label.value = name;
  await session.media.playback.seekTo(Duration.zero);
  await WidgetsBinding.instance.endOfFrame;
  final frames = <FrameTiming>[];
  final windowStartUs = DateTime.now().microsecondsSinceEpoch;
  var windowEndUs = 0;
  void record(List<FrameTiming> batch) => frames.addAll(batch);
  WidgetsBinding.instance.addTimingsCallback(record);
  try {
    await session.media.playback.play();
    await Future<void>.delayed(const Duration(seconds: sampleSeconds));
    await session.media.playback.pause();
    await WidgetsBinding.instance.endOfFrame;
    windowEndUs = DateTime.now().microsecondsSinceEpoch;
    await Future<void>.delayed(timingDeliveryWait);
  } finally {
    WidgetsBinding.instance.removeTimingsCallback(record);
  }
  frames.removeWhere((frame) {
    final finished = frame.timestampInMicroseconds(
      FramePhase.rasterFinishWallTime,
    );
    return finished < windowStartUs || finished > windowEndUs;
  });
  final seeks = <int>[];
  final source = session.document.state.document.source;
  for (final fraction in [.1, .8, .3, .9, .2, .7, .5, 0.0]) {
    final watch = Stopwatch()..start();
    await session.media.playback.seekTo(
      Duration(
        microseconds: (source.duration.inMicroseconds * fraction).round(),
      ),
    );
    if (session.media.playback.state.phase != VideoPlaybackPhase.paused) {
      throw StateError('Measured seek failed');
    }
    watch.stop();
    seeks.add(watch.elapsedMicroseconds);
  }
  return {
    'name': name,
    'startEpochMs': startEpochMs,
    'endEpochMs': DateTime.now().millisecondsSinceEpoch,
    'measuredFrameWindowStartUs': windowStartUs,
    'measuredFrameWindowEndUs': windowEndUs,
    'sampleSeconds': sampleSeconds,
    'build': distribution(frames.map((f) => f.buildDuration.inMicroseconds)),
    'raster': distribution(frames.map((f) => f.rasterDuration.inMicroseconds)),
    'totalSpan': distribution(frames.map((f) => f.totalSpan.inMicroseconds)),
    'nativeSeekAcknowledgement': distribution(seeks),
    'frameSpansUs': [
      for (final frame in frames) frame.totalSpan.inMicroseconds,
    ],
  };
}

// Controller-driven pointer cadence isolates drag preparation/paint cost. It
// does not synthesize native input or measure display/input-to-photon latency.
Future<Map<String, Object?>> measureDrag(
  VideoWorkspaceSession session, {
  required bool translate,
}) async {
  final source = session.document.state.document.source;
  await session.media.playback.seekTo(const Duration(seconds: 4));
  await Future<void>.delayed(Duration.zero);
  final point = Offset(source.width / 20, source.height / 20);
  if (!session.moving.begin(point)) {
    throw StateError('Drag fixture not selectable');
  }
  final revision = session.document.state.revision;
  final prepared = session.ink.state.plan;
  final frames = <FrameTiming>[], dispatch = <int>[];
  var invalidated = false;
  final start = DateTime.now().microsecondsSinceEpoch;
  var end = start;
  void record(List<FrameTiming> values) => frames.addAll(values);
  WidgetsBinding.instance.addTimingsCallback(record);
  final ticker = Ticker((elapsed) {
    final phase = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    final delta = translate
        ? Offset(20 * math.sin(phase), 12 * math.cos(phase))
        : Offset.zero;
    final watch = Stopwatch()..start();
    session.moving.move(point + delta);
    dispatch.add(watch.elapsedMicroseconds);
    if (session.document.state.revision != revision ||
        !identical(session.ink.state.plan, prepared)) {
      invalidated = true;
    }
  });
  try {
    ticker.start();
    await Future<void>.delayed(const Duration(seconds: sampleSeconds));
    ticker.stop();
    end = DateTime.now().microsecondsSinceEpoch;
    await Future<void>.delayed(timingDeliveryWait);
  } finally {
    ticker.dispose();
    WidgetsBinding.instance.removeTimingsCallback(record);
    session.moving.cancel();
  }
  frames.removeWhere((f) {
    final finish = f.timestampInMicroseconds(FramePhase.rasterFinishWallTime);
    return finish < start || finish > end;
  });
  if (invalidated) {
    throw StateError('Pointer draft rebuilt committed document or ink');
  }
  return {
    'name': translate ? 'Translated pointer draft' : 'Stationary pointer draft',
    'sampleSeconds': sampleSeconds,
    'dispatch': distribution(dispatch),
    'build': distribution(frames.map((f) => f.buildDuration.inMicroseconds)),
    'raster': distribution(frames.map((f) => f.rasterDuration.inMicroseconds)),
    'totalSpan': distribution(frames.map((f) => f.totalSpan.inMicroseconds)),
    'frameSpansUs': [
      for (final frame in frames) frame.totalSpan.inMicroseconds,
    ],
    'revisionUnchanged': session.document.state.revision == revision,
    'compiledPlanReused': identical(session.ink.state.plan, prepared),
  };
}

Future<void> runProbe() async {
  final report = <String, Object?>{
    'qualification': 'Private muted Release workspace; matched empty/detailed/warm workloads. Frame timings are engine build/raster, not GPU display or pointer latency. Native seek acknowledgement is not first-visible-frame latency. RSS and long/4K workloads require separate capture.',
  };
  VideoWorkspaceSession? session;
  try {
    final resources =
        '${File(Platform.resolvedExecutable).parent.path}/../Resources';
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
    session = VideoWorkspaceSession(
      document: workload(source, 0),
      player: NativeVideoPlayback(),
      mixer: NativeVideoAudioMixer(),
    );
    active.value = session;
    await session.ready;
    await WidgetsBinding.instance.endOfFrame;
    final results = <Map<String, Object?>>[];
    results.add(await measure(session, 'Empty overlay baseline'));
    final detail = workload(source, annotationCount);
    final preparationFrames = <FrameTiming>[];
    void recordPreparation(List<FrameTiming> batch) =>
        preparationFrames.addAll(batch);
    WidgetsBinding.instance.addTimingsCallback(recordPreparation);
    // A probe-owned ticker makes blocked preparation observable while the
    // actual player is paused. It is removed before playback measurements.
    final preparationTicks = <int>[];
    final preparationTicker = Ticker(
      (_) => preparationTicks.add(DateTime.now().microsecondsSinceEpoch),
    )..start();
    await WidgetsBinding.instance.endOfFrame;
    final preparationStartUs = DateTime.now().microsecondsSinceEpoch;
    var preparationEndUs = 0;
    final preparation = Stopwatch()..start();
    try {
      session.document.commit(detail);
      await waitFor(
        () =>
            identical(session!.ink.state.plan?.document, detail) &&
            !session.ink.state.preparing,
      );
      preparation.stop();
      await WidgetsBinding.instance.endOfFrame;
      preparationEndUs = DateTime.now().microsecondsSinceEpoch;
      preparationTicker.stop();
      await Future<void>.delayed(timingDeliveryWait);
    } finally {
      preparationTicker.dispose();
      WidgetsBinding.instance.removeTimingsCallback(recordPreparation);
    }
    preparationFrames.removeWhere((frame) {
      final finished = frame.timestampInMicroseconds(
        FramePhase.rasterFinishWallTime,
      );
      return finished < preparationStartUs || finished > preparationEndUs;
    });
    results.add(await measure(session, 'Detailed overlays first run'));
    results.add(await measure(session, 'Detailed overlays repeated run'));
    report.addAll({
      'success': true,
      'sourceWidth': source.width,
      'sourceHeight': source.height,
      'sourceDurationUs': source.duration.inMicroseconds,
      'annotationCount': annotationCount,
      'pathSegmentsPerAnnotation': pathSegments,
      'inkPreparationUs': preparation.elapsedMicroseconds,
      'preparationTickGap': preparationTicks.length < 2
          ? null
          : distribution([
              for (var i = 1; i < preparationTicks.length; i++)
                preparationTicks[i] - preparationTicks[i - 1],
            ]),
      'preparationTotalSpan': preparationFrames.isEmpty
          ? null
          : distribution(
              preparationFrames.map((f) => f.totalSpan.inMicroseconds),
            ),
      'workloads': results,
      'dragWorkloads': [
        await measureDrag(session, translate: false),
        await measureDrag(session, translate: true),
      ],
    });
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
    final output = Directory('${Directory.systemTemp.path}/video-native-probe');
    await output.create(recursive: true);
    await File('${output.path}/validation.json')
        .writeAsString(jsonEncode(report));
    label.value = jsonEncode(report);
  }
}
