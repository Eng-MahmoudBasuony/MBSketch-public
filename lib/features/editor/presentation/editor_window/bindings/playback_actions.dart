import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../../core/rendering/timeline.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../segment_preview/domain/preview_range.dart';
import '../../../../segment_preview/presentation/preview_range/preview_range_dialog.dart';
import '../../../../timeline_view/domain/sessions/playback_scope_cubit.dart';
import '../editor_session.dart';

final class PlaybackActions {
  PlaybackActions(this._window);

  final EditorSession _window;

  PreviewRange? get previewRange => _window.playbackScope.state.range;
  int? rangeRevision;

  void stop({bool resetTime = true}) {
    _window.previewStart.invalidate();
    _window.ticker.stop();
    unawaited(_window.audio.pause());
    if (_window.mounted) {
      _window.updateView(() {
        _window.playing = false;
        _window.preview = false;
        if (resetTime) _window.time = 0;
        _window.previewPlan = null;
        rangeRevision = null;
      });
    }
  }

  void choosePlaybackScope(PlaybackScope mode) {
    stop(resetTime: false);
    final s = _window.editor.state;
    _window.playbackScope.choose(mode, s.scene.id, s.selection);
  }

  Future<void> startPreview({
    bool sceneOnly = false,
    PreviewRange? range,
    ProjectPlan? temporaryPlan,
    bool Function()? temporaryIsCurrent,
  }) async {
    if (_window.cameraDraft != null) return;
    if (sceneOnly) choosePlaybackScope(PlaybackScope.scene);
    if (range != null) {
      choosePlaybackScope(PlaybackScope.selection);
      _window.playbackScope.adjust(range);
    }
    if (_window.exporting) return;
    final request = _window.previewStart.begin(
      planOverride: temporaryPlan,
      isCurrent: temporaryIsCurrent,
    );
    if (request == null) return;
    final plan = request.plan, scope = request.scope;
    _window.ticker.stop();
    if (_window.playing) _window.updateView(() => _window.playing = false);
    await request.pauseAudio();
    if (!request.isCurrent) return;
    _window.drawing.cancel();
    _window.previewPlan = plan;
    _window.updateView(() {
      rangeRevision = _window.editor.state.revision;
      _window.preview = true;
      _window.time = scope.startAt(_window.time);
      _window.playing = true;
      _window.playbackClock.begin(plan, _window.time);
    });
    _window.ticker.start();
    await _window.audio.seek(plan, _window.time, true);
  }

  Future<void> previewSelectedSegment() async {
    choosePlaybackScope(PlaybackScope.selection);
    await startPreview();
  }

  Future<void> adjustPreviewRange() async {
    final plan = _window.editor.state.plan, initial = previewRange;
    if (plan == null ||
        initial == null ||
        _window.playbackScope.state.mode != PlaybackScope.selection) {
      return;
    }
    final scope = _window.playbackScope.state;
    final wasPlaying = _window.playing;
    if (_window.playing) togglePlay();
    final sceneIndex = plan.segments.indexWhere(
      (s) => s.plan.scene.id == scope.sceneId,
    );
    final range = await showDialog<PreviewRange>(
      context: _window.context,
      builder: (_) => PreviewRangeDialog(
        plan: plan,
        sceneIndex: sceneIndex,
        selection: scope.ids,
        initial: initial,
        resolveMargins: _window.playbackScope.withMargins,
        showMargins:
            scope.target == PlaybackTarget.graphics ||
            scope.target == PlaybackTarget.camera,
      ),
    );
    if (!_window.mounted ||
        !identical(_window.editor.state.plan, plan) ||
        scope != _window.playbackScope.state) {
      return;
    }
    if (range != null) {
      _window.playbackScope.adjust(range);
      _window.time = range.start;
      if (_window.preview) seek(range.start);
    }
    if (wasPlaying && !_window.playing) togglePlay();
  }

  void _observeAudio(Future<void> operation) {
    unawaited(
      operation.catchError((Object error) {
        if (!_window.mounted) return;
        _window.message(
          _window.localize(AppString.audio, {'error': error.toString()}),
        );
      }),
    );
  }

  void _pausePlayback() {
    _window.ticker.stop();
    unawaited(_window.audio.pause());
    _window.updateView(() => _window.playing = false);
  }

  void tick(Duration elapsed) {
    final plan = _window.previewPlan;
    if (plan == null) return;
    final frame = _window.playbackClock.advance(
      elapsed,
      plan.duration,
      previewRange,
    );
    final next = frame.position;
    if (frame.restart) {
      _window.ticker.stop();
      _window.playbackClock.begin(plan, next);
      _window.time = next;
      _observeAudio(_window.audio.seek(plan, next, true));
      _window.ticker.start();
      return;
    }
    _window.time = next;
    _window.audio.updateDrawingGain(next);
    _observeAudio(_window.audio.updateNarration(plan, next));
    if (_window.playbackClock.enteredAudioPhase(plan, next)) {
      _observeAudio(_window.audio.seek(plan, next, true));
    }
    if (frame.finished) _pausePlayback();
  }

  void togglePlay() {
    if (!_window.preview) {
      _window.guarded(() => startPreview());
      return;
    }
    if (_window.playing) {
      _pausePlayback();
    } else {
      _window.time = _window.playbackScope.state.startAt(_window.time);
      _window.playbackClock.reanchor(_window.time);
      _window.ticker.start();
      _window.updateView(() => _window.playing = true);
      _observeAudio(
        _window.audio.seek(_window.previewPlan!, _window.time, true),
      );
    }
  }

  void seek(double value) {
    final plan = _window.previewPlan ?? _window.editor.state.plan;
    if (plan == null) return;
    value = value.clamp(0, plan.duration).toDouble();
    _window.ticker.stop();
    final range = previewRange;
    if (_window.playing &&
        range != null &&
        (value < range.start || value >= range.end)) {
      _window.playing = false;
    }
    _window.updateView(() {
      _window.time = value;
      _window.playbackClock.reanchor(value);
    });
    _observeAudio(_window.audio.seek(plan, value, _window.playing));
    if (_window.playing) _window.ticker.start();
  }
}
