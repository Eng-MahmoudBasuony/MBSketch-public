// Isolated native held-frame clock contract, not a public workspace or UI gate.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:mbsketch/features/drawing/drawing_stroke.dart';
import 'package:mbsketch/features/video_annotation/application/video_playback_cubit.dart';
import 'package:mbsketch/features/video_annotation/application/video_workspace_session.dart';
import 'package:mbsketch/features/video_annotation/domain/video_annotation_document.dart';
import 'package:mbsketch/features/video_annotation/domain/video_source.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/native_video_audio_mixer.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/native_video_playback.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/video_document_codec.dart';
import 'package:mbsketch/features/video_annotation/presentation/video_ink_viewport.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MaterialApp(home: _Probe()));
}

class _Probe extends StatefulWidget {
  const _Probe();
  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  VideoWorkspaceSession? session;
  String status = 'Preparing native held-frame drawing contract';
  @override
  void initState() {
    super.initState();
    unawaited(run());
  }

  Future<void> run() async {
    final output = Directory('${Directory.systemTemp.path}/video-native-probe');
    await output.create(recursive: true);
    final report = <String, Object?>{
      'qualification': 'Native controller and serialization contract only; not manual drawing, continuous visual parity, performance or audio sync acceptance',
    };
    VideoWorkspaceSession? owner;
    try {
      final resources =
          '${File(Platform.resolvedExecutable).parent.parent.path}/Resources';
      final metadata = jsonDecode(
        await File('$resources/probe-metadata.json').readAsString(),
      ) as Map<String, dynamic>;
      final source = VideoSource(
        path: '$resources/probe.mov',
        fingerprint: metadata['fingerprint'],
        width: metadata['width'],
        height: metadata['height'],
        duration: Duration(microseconds: metadata['durationUs']),
        firstPresentationTime: Duration(microseconds: metadata['originUs']),
        hasAudio: metadata['hasAudio'],
        frameTimes: (metadata['frameTimesUs'] as List).map(
          (v) => Duration(microseconds: v),
        ),
        frameTicks: (metadata['frameTicks'] as List).map(
          (v) => SourceFrameTime(v[0], v[1]),
        ),
      );
      final original = VideoAnnotationDocument(
        id: 'native-clock-contract',
        title: 'Native VFR drawing clock',
        source: source,
      );
      final workspace = VideoWorkspaceSession(
        document: original,
        player: NativeVideoPlayback(),
        mixer: const NativeVideoAudioMixer(),
      );
      owner = workspace;
      setState(() => session = workspace);
      await workspace.ready;
      final playback = workspace.media.playback;
      final held = playback.stream.firstWhere(
        (state) =>
            state.phase == VideoPlaybackPhase.playing &&
            state.frame != null &&
            state.frame!.clockTime - state.frame!.presentationTime >=
                const Duration(milliseconds: 10),
      );
      await playback.play();
      await held.timeout(const Duration(seconds: 5));
      await playback.pause();
      await Future<void>.delayed(Duration.zero);
      final frame = playback.state.frame!;
      if (frame.clockTime - frame.presentationTime <
          const Duration(milliseconds: 10)) {
        throw StateError('No actual held native image was captured.');
      }
      final editing = workspace.editing;
      if (editing.state.anchor?.frame != frame.presentationTime ||
          editing.state.startTime != frame.clockTime) {
        throw StateError('Paused native clock and drawing anchor differ.');
      }
      // Authored fixture coordinates are only input to this isolated contract.
      final applied = editing.complete(
        scope: editing.state.scope,
        stroke: DrawingStroke(
          tool: DrawingTool.singleUnderline,
          style: const DrawingStyle(),
          points: [const Offset(100, 220), const Offset(200, 220)],
        ),
        drawDuration: const Duration(milliseconds: 500),
        name: 'Native held-frame mark',
      );
      final document = workspace.document.state.document;
      final annotation = document.annotations.single;
      final reopened = VideoDocumentCodec()
          .decode(VideoDocumentCodec().encode(VideoDocumentFile(document)))
          .document;
      if (!applied ||
          annotation.timing.start != frame.clockTime ||
          reopened.annotations.single.timing.start != frame.clockTime ||
          workspace.document.state.revision != 1) {
        throw StateError(
          'Native drawing start was lost in commit or serialization.',
        );
      }
      workspace.document.undo();
      if (!identical(workspace.document.state.document, original)) {
        throw StateError('Native drawing Undo did not restore the document.');
      }
      report.addAll({
        'sandbox': Platform.environment['APP_SANDBOX_CONTAINER_ID'] != null,
        'displayedFrameUs': frame.presentationTime.inMicroseconds,
        'pausedClockUs': frame.clockTime.inMicroseconds,
        'annotationStartUs': annotation.timing.start.inMicroseconds,
        'serializedStartUs':
            reopened.annotations.single.timing.start.inMicroseconds,
        'singleUndoRestored': true,
      });
      // Unmount the borrowed texture before releasing its native owner.
      setState(() {
        session = null;
        status = 'Native clock contract complete';
      });
      await WidgetsBinding.instance.endOfFrame;
      await workspace.close();
      owner = null;
      report['routeReleased'] = true;
      report['success'] = true;
    } catch (error, stack) {
      report.addAll({'success': false, 'error': '$error', 'stack': '$stack'});
    } finally {
      if (owner != null) {
        setState(() => session = null);
        await WidgetsBinding.instance.endOfFrame;
        try {
          await owner.close();
        } catch (error) {
          report['cleanupError'] = '$error';
        }
      }
      await File('${output.path}/validation.json')
          .writeAsString(jsonEncode(report));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        Text(status),
        if (session case final current?)
          Expanded(
            child: VideoInkViewport(
              playback: current.media.playback,
              ink: current.ink,
              renderer: current.renderer,
            ),
          ),
      ],
    ),
  );
}
