import 'dart:math' as math;

import '../domain/tracking_path.dart';
import '../domain/tracking_correction.dart';
import '../domain/frame_transform.dart';
import '../domain/tracking_region.dart';
import '../domain/video_source.dart';
import '../domain/video_annotation_document.dart';
import '../domain/video_tracking_target.dart';
import 'tracking_engine.dart';
import 'tracking_session_cubit.dart';
import 'video_document_cubit.dart';
import 'video_target_draft.dart';

/// Owns one temporary analysis/review session. Document/history and the engine
/// are borrowed. Corrections remain local until one explicit document commit.
class VideoTrackingReview {
  VideoTrackingReview.newTarget({
    required this.owner,
    required TrackingEngine engine,
    required VideoTargetDraft draft,
  }) : _newTarget = draft,
       _originalTarget = null,
       _source = owner.state.document,
       analysis = TrackingSessionCubit(engine, identity: draft.target.identity);

  VideoTrackingReview.existingTarget({
    required this.owner,
    required TrackingEngine engine,
    required String targetId,
  }) : _newTarget = null,
       _source = owner.state.document,
       _originalTarget = owner.state.document.targets
           .where((target) => target.id == targetId)
           .single,
       analysis = TrackingSessionCubit(
         engine,
         identity: owner.state.document.targets
             .where((target) => target.id == targetId)
             .single
             .identity,
       ) {
    analysis.replaceDraft(
      _originalTarget!.identity,
      path: _originalTarget.path,
    );
  }

  final VideoDocumentCubit owner;
  final TrackingSessionCubit analysis;
  final VideoTargetDraft? _newTarget;
  final VideoTrackingTarget? _originalTarget;
  final VideoAnnotationDocument _source;
  final _corrections = <Duration, TrackingSample>{};
  final _intervals = <({Duration start, Duration end})>[];
  int _generation = 0;
  bool _closed = false;
  bool _applied = false;

  VideoTrackingTarget get target => _newTarget?.target ?? _originalTarget!;

  VideoAnnotationDocument _current() {
    final current = owner.state.document;
    if (_closed ||
        _applied ||
        owner.isClosed ||
        current.id != _source.id ||
        !identical(current.source, _source.source)) {
      throw StateError('Tracking review belongs to a changed document.');
    }
    final original = _originalTarget;
    if (original != null) {
      final matches = current.targets.where((item) => item.id == original.id);
      if (matches.length != 1) throw StateError('Tracking target was removed.');
      final latest = matches.single;
      if (latest.identity != original.identity ||
          latest.anchorTime != original.anchorTime ||
          !identical(latest.region, original.region) ||
          !identical(latest.viewport, original.viewport)) {
        throw StateError('Tracking target changed during review.');
      }
      // An explicit draft correction may replace the opened value, but must not
      // overwrite another correction committed at that frame in the meantime.
      for (final time in _corrections.keys) {
        final before = original.path?.sampleAtFrame(time);
        final now = latest.path?.sampleAtFrame(time);
        if (now?.origin == TrackingSampleOrigin.manual &&
            (before?.origin != now?.origin ||
                before?.status != now?.status ||
                before?.transform != now?.transform)) {
          throw StateError('A reviewed correction changed in the document.');
        }
      }
    }
    return current;
  }

  VideoSource get currentSource => _current().source;

  /// Resolve a requested start against known, current geometry. A lost frame
  /// needs a manual correction before analysis can restart; never guess its ROI.
  ({TrackingRegion region, TrackingRegion viewport, FrameTransform transform})
  analysisAnchor(TrackingRequest request) {
    final current = _current();
    if (request.identity != target.identity ||
        request.start >= current.source.duration ||
        current.source.frameAt(request.start) != request.start) {
      throw StateError(
        'Analysis request belongs to a changed target or frame.',
      );
    }
    var sample = analysis.state.path?.sampleAtFrame(request.start);
    if (_originalTarget != null) {
      final committed = current.targets
          .where((item) => item.id == target.id)
          .single
          .path
          ?.sampleAtFrame(request.start);
      if (committed?.origin == TrackingSampleOrigin.manual &&
          !_corrections.containsKey(request.start)) {
        sample = committed;
      }
    }
    final FrameTransform transform;
    if (sample != null) {
      if (sample.status != TrackingStatus.valid) {
        throw StateError(
          'Correct the unavailable target before restarting analysis.',
        );
      }
      transform = sample.transform!;
    } else if (request.start == target.anchorTime) {
      transform = FrameTransform.identity;
    } else {
      throw StateError('No valid target geometry at the analysis start.');
    }
    final region = target.region, viewport = target.viewport;
    final corners = [
      transform.map(region.x.toDouble(), region.y.toDouble()),
      transform.map((region.x + region.width).toDouble(), region.y.toDouble()),
      transform.map(region.x.toDouble(), (region.y + region.height).toDouble()),
      transform.map(
        (region.x + region.width).toDouble(),
        (region.y + region.height).toDouble(),
      ),
    ];
    final left = corners
        .map((point) => point.x)
        .reduce(math.min)
        .floor()
        .clamp(viewport.x, viewport.x + viewport.width)
        .toInt();
    final top = corners
        .map((point) => point.y)
        .reduce(math.min)
        .floor()
        .clamp(viewport.y, viewport.y + viewport.height)
        .toInt();
    final right = corners
        .map((point) => point.x)
        .reduce(math.max)
        .ceil()
        .clamp(viewport.x, viewport.x + viewport.width)
        .toInt();
    final bottom = corners
        .map((point) => point.y)
        .reduce(math.max)
        .ceil()
        .clamp(viewport.y, viewport.y + viewport.height)
        .toInt();
    if (right - left < TrackingRegion.minimumExtent ||
        bottom - top < TrackingRegion.minimumExtent) {
      throw StateError('Target is outside the analysis viewport.');
    }
    return (
      region: TrackingRegion(left, top, right - left, bottom - top),
      viewport: viewport,
      transform: transform,
    );
  }

  Future<void> analyze(Duration start, Duration end) async {
    final current = _current();
    if (start.isNegative ||
        end <= start ||
        end > current.source.duration ||
        current.source.frameAt(start) != start) {
      throw ArgumentError('Analysis must start on a source frame.');
    }
    // New targets are anchored at the selected image. Earlier frames require a
    // separately qualified backwards tracker, not an implicit identity guess.
    if (_newTarget != null &&
        (start < target.anchorTime ||
            (analysis.state.path == null && start != target.anchorTime))) {
      throw ArgumentError('Initial analysis must start at its target anchor.');
    }
    final generation = ++_generation;
    final accepted = await analysis.analyze(start, end);
    if (accepted &&
        !_closed &&
        generation == _generation &&
        analysis.state.phase == TrackingAnalysisPhase.idle) {
      _intervals.add((start: start, end: end));
    }
  }

  void cancelAnalysis() {
    _generation++;
    analysis.cancelAnalysis();
  }

  void correctRegion(Duration frame, TrackingRegion observed) => correct(
    TrackingCorrection.fromRegions(
      frame: frame,
      original: target.region,
      observed: observed,
      viewport: target.viewport,
    ),
  );

  void correct(TrackingSample sample) {
    final current = _current();
    if (sample.origin != TrackingSampleOrigin.manual ||
        sample.presentationTime >= current.source.duration ||
        current.source.frameAt(sample.presentationTime) !=
            sample.presentationTime) {
      throw ArgumentError('Correction must address a displayed source frame.');
    }
    final path = analysis.state.path;
    if (path == null) {
      throw StateError('Analyze the target before correcting it.');
    }
    _generation++;
    _corrections[sample.presentationTime] = sample;
    analysis.replaceDraft(target.identity, path: path.withManualSample(sample));
  }

  VideoAnnotationDocument preview() {
    final current = _current();
    final path = analysis.state.path;
    if (path == null || analysis.state.phase != TrackingAnalysisPhase.idle) {
      throw StateError('Tracking analysis is not ready for review.');
    }
    final draft = _newTarget;
    if (draft != null) return draft.preview(current, path);
    final latest = current.targets.where((item) => item.id == target.id).single;
    var merged =
        latest.path ?? TrackingPath(identity: target.identity, samples: []);
    for (final interval in _intervals) {
      merged = merged.replaceAnalysis(
        resultIdentity: path.identity,
        start: interval.start,
        end: interval.end,
        replacements: path.samples.where(
          (sample) =>
              sample.origin == TrackingSampleOrigin.analysis &&
              sample.presentationTime >= interval.start &&
              sample.presentationTime < interval.end,
        ),
      );
    }
    for (final correction in _corrections.values) {
      merged = merged.withManualSample(correction);
    }
    return current.copyWith(
      targets: [
        for (final item in current.targets)
          item.id == target.id ? item.withPath(merged) : item,
      ],
    );
  }

  bool apply() {
    final changed = owner.commit(preview());
    _applied = true;
    return changed;
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await analysis.close();
  }
}
