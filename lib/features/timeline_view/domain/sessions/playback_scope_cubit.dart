import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/rendering/audio_timeline.dart';
import '../../../../core/rendering/timeline.dart';
import '../../../focus/domain/focus_effect.dart';
import '../../../segment_preview/domain/preview_range.dart';

enum PlaybackScope { project, scene, selection }

enum PlaybackTarget { graphics, camera, voiceover, music }

const _retain = Object();

/// Editor-only intent and bounds. Display zoom and document history are separate.
@immutable
class PlaybackScopeState {
  PlaybackScopeState({
    this.mode = PlaybackScope.project,
    this.target = PlaybackTarget.graphics,
    this.sceneId,
    this.cameraId,
    this.audioClipId,
    Set<String> ids = const {},
    this.range,
    this.name = '',
    this.reason,
    this.loop = false,
    this.before = .5,
    this.after = .5,
    this.fitRequest = 0,
  }) : ids = Set.unmodifiable(ids);
  final PlaybackScope mode;
  final PlaybackTarget target;
  final String? sceneId, cameraId, audioClipId, reason;
  final Set<String> ids;
  final PreviewRange? range;
  final String name;
  final bool loop;
  final double before, after;
  final int fitRequest;
  bool get playable => range != null;
  double startAt(double current) {
    final r = range;
    if (r == null) return 0;
    return current.isFinite && current >= r.start && current < r.end - 1e-6
        ? current
        : r.start;
  }

  PlaybackScopeState copyWith({
    PlaybackScope? mode,
    PlaybackTarget? target,
    Object? sceneId = _retain,
    Object? cameraId = _retain,
    Object? audioClipId = _retain,
    Set<String>? ids,
    Object? range = _retain,
    String? name,
    Object? reason = _retain,
    bool? loop,
    double? before,
    double? after,
    int? fitRequest,
  }) => PlaybackScopeState(
    mode: mode ?? this.mode,
    target: target ?? this.target,
    sceneId: identical(sceneId, _retain) ? this.sceneId : sceneId as String?,
    cameraId: identical(cameraId, _retain)
        ? this.cameraId
        : cameraId as String?,
    audioClipId: identical(audioClipId, _retain)
        ? this.audioClipId
        : audioClipId as String?,
    ids: ids == null ? this.ids : Set.unmodifiable(ids),
    range: identical(range, _retain) ? this.range : range as PreviewRange?,
    name: name ?? this.name,
    reason: identical(reason, _retain) ? this.reason : reason as String?,
    loop: loop ?? this.loop,
    before: before ?? this.before,
    after: after ?? this.after,
    fitRequest: fitRequest ?? this.fitRequest,
  );
  @override
  bool operator ==(Object other) =>
      other is PlaybackScopeState &&
      mode == other.mode &&
      target == other.target &&
      sceneId == other.sceneId &&
      cameraId == other.cameraId &&
      audioClipId == other.audioClipId &&
      setEquals(ids, other.ids) &&
      name == other.name &&
      reason == other.reason &&
      loop == other.loop &&
      before == other.before &&
      after == other.after &&
      fitRequest == other.fitRequest &&
      range?.start == other.range?.start &&
      range?.end == other.range?.end &&
      range?.loop == other.range?.loop &&
      range?.before == other.range?.before &&
      range?.after == other.range?.after;
  @override
  int get hashCode => Object.hash(
    mode,
    target,
    sceneId,
    cameraId,
    audioClipId,
    Object.hashAllUnordered(ids),
    name,
    reason,
    loop,
    before,
    after,
    range?.start,
    range?.end,
    range?.loop,
    fitRequest,
    range?.before,
    range?.after,
  );
}

class PlaybackScopeCubit extends Cubit<PlaybackScopeState> {
  PlaybackScopeCubit() : super(PlaybackScopeState());
  ProjectPlan? _plan;
  String? _projectId;

  /// Called on editor changes, never from build or a clock callback.
  void reconcile(ProjectPlan? plan, String sceneId, Set<String> selection) {
    if (plan != null && _projectId != plan.project.id) {
      _projectId = plan.project.id;
      _plan = plan;
      emit(PlaybackScopeState());
    }
    final changed = !identical(plan, _plan);
    _plan = plan;
    var next = state;
    if (state.mode == PlaybackScope.scene && state.sceneId != sceneId) {
      next = state.copyWith(sceneId: sceneId);
    } else if (state.mode == PlaybackScope.selection &&
        (state.sceneId != sceneId ||
            (state.target == PlaybackTarget.graphics &&
                !setEquals(state.ids, selection)))) {
      next = state.copyWith(
        sceneId: sceneId,
        ids: selection,
        target: PlaybackTarget.graphics,
        cameraId: null,
        audioClipId: null,
      );
    } else if (!changed && state.range != null) {
      return;
    }
    emit(_resolve(next));
  }

  void choose(PlaybackScope mode, String sceneId, Set<String> selection) {
    if (mode == PlaybackScope.selection &&
        state.mode == mode &&
        state.target != PlaybackTarget.graphics &&
        state.sceneId == sceneId) {
      emit(
        _resolve(state.copyWith(range: null, fitRequest: state.fitRequest + 1)),
      );
      return;
    }
    emit(
      _resolve(
        state.copyWith(
          mode: mode,
          fitRequest: state.fitRequest + 1,
          sceneId: sceneId,
          target: PlaybackTarget.graphics,
          cameraId: null,
          audioClipId: null,
          ids: selection,
          range: null,
          reason: null,
        ),
      ),
    );
  }

  void chooseClip(
    PlaybackTarget target,
    String sceneId, {
    String? cameraId,
    String? audioClipId,
  }) {
    emit(
      _resolve(
        state.copyWith(
          mode: PlaybackScope.selection,
          fitRequest: state.fitRequest + 1,
          target: target,
          sceneId: sceneId,
          cameraId: cameraId,
          audioClipId: audioClipId,
          ids: const {},
          range: null,
          reason: null,
        ),
      ),
    );
  }

  void setLoop(bool loop) => emit(
    state.copyWith(
      loop: loop,
      range: state.range?.copyWith(loop: loop),
    ),
  );
  PreviewRange withMargins(double before, double after) {
    final range = _resolve(state.copyWith(before: before, after: after)).range;
    if (range == null) {
      throw const FormatException('No playable segment is available.');
    }
    return range;
  }

  void adjust(PreviewRange range) {
    if (state.mode != PlaybackScope.selection || _plan == null) return;
    final bounded = range.bounded(_plan!.duration);
    emit(
      state.copyWith(
        range: bounded,
        loop: bounded.loop,
        before: bounded.before,
        after: bounded.after,
      ),
    );
  }

  PlaybackScopeState _resolve(PlaybackScopeState next) {
    final plan = _plan;
    if (plan == null || plan.duration <= 0) {
      return next.copyWith(
        range: null,
        name: '',
        reason: 'No playable segment is available.',
      );
    }
    if (next.mode == PlaybackScope.project) {
      return next.copyWith(
        range: PreviewRange(0, plan.duration, loop: next.loop),
        name: plan.project.title,
        reason: null,
      );
    }
    final index = plan.segments.indexWhere(
      (s) => s.plan.scene.id == next.sceneId,
    );
    if (index < 0) {
      return next.copyWith(
        range: null,
        name: '',
        reason: 'No playable segment is available.',
      );
    }
    final segment = plan.segments[index], scene = segment.plan.scene;
    try {
      PreviewRange range;
      String name;
      String? description;
      if (next.mode == PlaybackScope.scene) {
        // Includes this scene's incoming transition and completed hold.
        range = PreviewRange(segment.start, segment.end, loop: next.loop);
        name = scene.name;
      } else if (next.target == PlaybackTarget.graphics) {
        range = PreviewRange.selected(
          plan,
          index,
          next.ids,
          before: next.before,
          after: next.after,
          loop: next.loop,
        );
        name = scene.graphics
            .where((g) => next.ids.contains(g.id))
            .map((g) => g.name)
            .join(', ');
      } else if (next.target == PlaybackTarget.camera) {
        final camera = scene.cameras
            .where((c) => c.id == next.cameraId && c.enabled)
            .firstOrNull;
        if (camera == null) {
          throw const FormatException('No playable segment is available.');
        }
        final effect = FocusEffect.of(camera);
        range = PreviewRange(
          segment.contentStart + camera.start - next.before,
          segment.contentStart + (effect?.end ?? camera.end) + next.after,
          loop: next.loop,
          before: next.before,
          after: next.after,
        );
        name = effect == null
            ? 'Camera'
            : scene.graphics
                  .where((g) => effect.targetIds.contains(g.id))
                  .map((g) => g.name)
                  .join(' · ');
        if (effect != null &&
            !scene.graphics.any((g) => effect.targetIds.contains(g.id))) {
          description = 'Missing focus targets';
        }
      } else if (next.target == PlaybackTarget.voiceover) {
        if (scene.voiceover == null) {
          throw const FormatException('No playable segment is available.');
        }
        if (next.audioClipId == null) {
          name = scene.audioClips.map((c) => c.clip.name).join(', ');
          range = PreviewRange(
            segment.contentStart,
            segment.end,
            loop: next.loop,
          );
        } else {
          final placement = scene.audioClips
              .where((c) => c.id == next.audioClipId)
              .firstOrNull;
          if (placement == null) {
            throw const FormatException('No playable segment is available.');
          }
          final start = segment.contentStart + placement.start;
          final region = resolveAudioRegions(plan)
              .where(
                (r) =>
                    identical(r.clip, placement.clip) &&
                    (r.start - start).abs() < 1e-6,
              )
              .firstOrNull;
          if (region == null || region.duration <= 0) {
            throw const FormatException('No playable segment is available.');
          }
          name = placement.clip.name;
          range = PreviewRange(
            region.start,
            region.start + region.duration,
            loop: next.loop,
          );
        }
      } else {
        final music = plan.project.music;
        if (music == null) {
          throw const FormatException('No playable segment is available.');
        }
        name = music.name;
        range = PreviewRange(0, plan.duration, loop: next.loop);
      }
      // Project/scene can legitimately be shorter than the editable selection minimum.
      if (range.end <= range.start) {
        throw const FormatException('No playable segment is available.');
      }
      if (next.mode == PlaybackScope.selection) {
        range = range.bounded(plan.duration);
      }
      return next.copyWith(range: range, name: name, reason: description);
    } on FormatException catch (e) {
      return next.copyWith(range: null, name: '', reason: e.message.toString());
    }
  }
}
