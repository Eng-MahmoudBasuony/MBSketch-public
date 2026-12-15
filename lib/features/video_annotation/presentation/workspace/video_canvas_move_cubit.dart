import 'dart:async';
import 'dart:ui';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/frame_transform.dart';
import '../../domain/sessions/video_document_cubit.dart';
import '../../domain/sessions/video_playback_cubit.dart';
import '../../domain/video_ink_plan.dart';
import 'video_canvas_hit_test.dart';
import 'video_geometry_draft_cubit.dart';
import 'video_ink_cubit.dart';

class VideoCanvasMoveState {
  const VideoCanvasMoveState({
    this.ink,
    this.plan,
    this.offset = Offset.zero,
    this.awaitingPreparation = false,
  });
  final PreparedVideoInk? ink;
  final VideoInkPlan? plan;
  final Offset offset;
  final bool awaitingPreparation;
}

/// Paused pointer gestures borrow compiled ink. Movement translates the existing
/// picture only; compilation and committed history run once on pointer release.
class VideoCanvasMoveCubit extends Cubit<VideoCanvasMoveState> {
  VideoCanvasMoveCubit({
    required this.document,
    required this.playback,
    required this.ink,
  }) : super(const VideoCanvasMoveState()) {
    _documentChanges = document.stream.listen((_) {
      if (!_committing &&
          (!state.awaitingPreparation ||
              document.state.revision != _appliedRevision)) {
        cancel();
      }
    });
    _playbackChanges = playback.stream.listen((_) {
      if (!_currentFrame()) cancel();
    });
    _inkChanges = ink.stream.listen((next) {
      if (state.awaitingPreparation && !next.preparing) cancel();
    });
  }
  final VideoDocumentCubit document;
  final VideoPlaybackCubit playback;
  final VideoInkCubit ink;
  late final StreamSubscription<VideoDocumentState> _documentChanges;
  late final StreamSubscription<VideoPlaybackState> _playbackChanges;
  late final StreamSubscription<VideoInkState> _inkChanges;
  VideoGeometryDraftCubit? _geometry;
  Offset? _pointer;
  FrameTransform? _inverse;
  Duration? _frame, _clock;
  int? _revision, _appliedRevision;
  bool _committing = false, _closing = false;

  bool _currentFrame() =>
      playback.state.phase == VideoPlaybackPhase.paused &&
      playback.state.frame?.presentationTime == _frame &&
      playback.state.frame?.clockTime == _clock;

  /// Reverse committed order matches compositing. Hidden/locked, lost tracking,
  /// clipped and exiting items cannot capture a geometry gesture. Exit motion
  /// belongs to playback; edit its geometry at a stable drawing/hold frame.
  bool begin(Offset point) {
    if (_closing ||
        isClosed ||
        state.awaitingPreparation ||
        !point.dx.isFinite ||
        !point.dy.isFinite) {
      return false;
    }
    cancel();
    final prepared = ink.state.plan, media = playback.state;
    if (prepared == null ||
        ink.state.preparing ||
        ink.state.error != null ||
        media.phase != VideoPlaybackPhase.paused ||
        media.frame == null ||
        !identical(prepared.document, document.state.document)) {
      return false;
    }
    final frame = media.frame!;
    final item = VideoCanvasHitTest.pick(
      prepared,
      point,
      displayedFrame: frame.presentationTime,
      clock: frame.clockTime,
    );
    if (item != null) {
      final inverse = item
          .transformAtFrame(
            frame.presentationTime,
            prepared.document.source.fingerprint,
          )!
          .inverse;
      _geometry = VideoGeometryDraftCubit(
        owner: document,
        annotation: item.annotation,
      );
      _pointer = point;
      _inverse = inverse;
      _frame = frame.presentationTime;
      _clock = frame.clockTime;
      _revision = document.state.revision;
      emit(VideoCanvasMoveState(ink: item, plan: prepared));
      return true;
    }
    return false;
  }

  void move(Offset point) {
    if (_closing ||
        _geometry == null ||
        !point.dx.isFinite ||
        !point.dy.isFinite) {
      return;
    }
    if (!_currentFrame() || document.state.revision != _revision) {
      cancel();
      return;
    }
    final delta = point - _pointer!;
    final inverse = _inverse!;
    final offset = Offset(
      inverse.a * delta.dx + inverse.b * delta.dy,
      inverse.c * delta.dx + inverse.d * delta.dy,
    );
    if (!offset.dx.isFinite || !offset.dy.isFinite) {
      cancel();
      return;
    }
    if (offset == state.offset) return;
    final original = state.ink!.annotation.graphic;
    _geometry!.edit(x: original.x + offset.dx, y: original.y + offset.dy);
    emit(
      VideoCanvasMoveState(ink: state.ink, plan: state.plan, offset: offset),
    );
  }

  bool finish() {
    if (_closing || _geometry == null) return false;
    if (!_currentFrame() || document.state.revision != _revision) {
      cancel();
      return false;
    }
    _committing = true;
    try {
      final changed = _geometry!.apply();
      if (changed) {
        _appliedRevision = document.state.revision;
        emit(
          VideoCanvasMoveState(
            ink: state.ink,
            plan: state.plan,
            offset: state.offset,
            awaitingPreparation: true,
          ),
        );
        final geometry = _geometry!;
        _geometry = null;
        unawaited(geometry.close());
      } else {
        cancel();
      }
      return changed;
    } finally {
      _committing = false;
    }
  }

  void cancel() {
    final geometry = _geometry;
    _geometry = null;
    if (geometry != null) unawaited(geometry.close());
    _pointer = null;
    _inverse = null;
    _frame = _clock = null;
    _revision = _appliedRevision = null;
    if (!isClosed) emit(const VideoCanvasMoveState());
  }

  @override
  Future<void> close() async {
    _closing = true;
    cancel();
    await Future.wait([
      _documentChanges.cancel(),
      _playbackChanges.cancel(),
      _inkChanges.cancel(),
    ]);
    await super.close();
  }
}
