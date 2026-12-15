import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../drawing/domain/drawing_stroke.dart';
import '../../drawing/domain/sessions/drawing_cubit.dart';
import 'annotation_timing.dart';
import 'sessions/video_document_cubit.dart';
import 'sessions/video_playback_cubit.dart';
import 'video_annotation_edits.dart';

class VideoDrawingState {
  const VideoDrawingState({
    required this.scope,
    this.anchor,
    this.startTime,
    this.error,
  });
  final int scope;
  final VideoDrawingAnchor? anchor;
  // Tracking addresses the displayed image PTS; drawing starts at the paused
  // media clock, which can be later while that image is held by VFR playback.
  final Duration? startTime;
  final Object? error;
}

/// Owns the paused-frame editing context, borrowing document/playback/drawing.
/// A seek, playback or document edit invalidates a gesture before it can commit.
/// Playing ticks never perform inverse geometry or rebuild document history.
class VideoDrawingSession extends Cubit<VideoDrawingState> {
  VideoDrawingSession({
    required this.document,
    required this.playback,
    required this.drawing,
  }) : super(const VideoDrawingState(scope: 0)) {
    _documentSubscription = document.stream.listen((_) => _refresh());
    _playbackSubscription = playback.stream.listen((next) {
      final pausedClockChanged =
          next.phase == VideoPlaybackPhase.paused &&
          next.frame?.clockTime != _pausedClock;
      if (next.phase != _phase ||
          next.frame?.presentationTime != _frame ||
          pausedClockChanged) {
        _phase = next.phase;
        _frame = next.frame?.presentationTime;
        _pausedClock = next.phase == VideoPlaybackPhase.paused
            ? next.frame?.clockTime
            : null;
        // Once disabled, raw playing frames need no draft invalidation work.
        if (state.anchor != null || next.phase == VideoPlaybackPhase.paused) {
          _refresh();
        }
      }
    });
    _refresh();
  }
  final VideoDocumentCubit document;
  final VideoPlaybackCubit playback;
  final DrawingCubit drawing;
  late final StreamSubscription<VideoDocumentState> _documentSubscription;
  late final StreamSubscription<VideoPlaybackState> _playbackSubscription;
  VideoPlaybackPhase? _phase;
  Duration? _frame, _pausedClock;
  String? _targetId;
  int? _anchorRevision;

  void selectTarget(String? id) {
    if (id == _targetId) return;
    _targetId = id;
    _refresh();
  }

  void _refresh() {
    if (isClosed) return;
    drawing.cancel();
    VideoDrawingAnchor? anchor;
    Duration? startTime;
    Object? error;
    final media = playback.state;
    _anchorRevision = document.state.revision;
    if (media.phase == VideoPlaybackPhase.paused &&
        media.frame != null &&
        identical(media.source, document.state.document.source)) {
      try {
        final clock = media.frame!.clockTime;
        if (clock.isNegative ||
            clock > document.state.document.source.duration) {
          throw StateError('Drawing clock is outside the source video.');
        }
        anchor = VideoDrawingAnchor.capture(
          document.state.document,
          media.frame!.presentationTime,
          targetId: _targetId,
        );
        anchor.supportedDrawingScale();
        startTime = clock;
      } catch (cause) {
        anchor = null;
        error = cause;
      }
    }
    emit(
      VideoDrawingState(
        scope: state.scope + 1,
        anchor: anchor,
        startTime: startTime,
        error: error,
      ),
    );
  }

  bool complete({
    required int scope,
    required DrawingStroke stroke,
    required Duration drawDuration,
    required String name,
    Duration? hold,
    Duration exitDuration = Duration.zero,
  }) {
    final anchor = state.anchor, startTime = state.startTime;
    // Cubit stream notifications are asynchronous. Validate current owners at
    // the intent boundary, not only the most recently delivered draft state.
    if (scope != state.scope ||
        anchor == null ||
        startTime == null ||
        _anchorRevision != document.state.revision ||
        playback.state.phase != VideoPlaybackPhase.paused ||
        playback.state.frame?.presentationTime != anchor.frame ||
        playback.state.frame?.clockTime != startTime ||
        !identical(playback.state.source, document.state.document.source)) {
      return false;
    }
    final changed = document.commit(
      VideoAnnotationEdits.addStroke(
        document: document.state.document,
        anchor: anchor,
        stroke: stroke,
        name: name,
        timing: AnnotationTiming(
          start: startTime,
          drawDuration: drawDuration,
          hold: hold,
          exitDuration: exitDuration,
        ),
      ),
    );
    if (changed) _refresh();
    return changed;
  }

  @override
  Future<void> close() async {
    await Future.wait([
      _documentSubscription.cancel(),
      _playbackSubscription.cancel(),
    ]);
    drawing.cancel();
    await super.close();
  }
}
