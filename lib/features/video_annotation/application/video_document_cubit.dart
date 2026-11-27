import 'dart:collection';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../domain/tracking_path.dart';
import '../domain/video_annotation_document.dart';
import '../domain/video_source.dart';

class VideoDocumentState {
  const VideoDocumentState({
    required this.document,
    this.revision = 0,
    this.canUndo = false,
    this.canRedo = false,
  });
  final VideoAnnotationDocument document;
  final int revision;
  final bool canUndo, canRedo;
}

/// Owns committed video changes/history only. Playback and analysis drafts have
/// their own lifetimes and never enter this history until explicitly applied.
class VideoDocumentCubit extends Cubit<VideoDocumentState> {
  VideoDocumentCubit(VideoAnnotationDocument document)
    : super(VideoDocumentState(document: document));
  // Same bounded history depth as the existing drawing editor. Snapshots share
  // immutable assets/tracking samples rather than copying media bytes.
  static const historyLimit = 100;
  final _undo = ListQueue<VideoAnnotationDocument>();
  final _redo = ListQueue<VideoAnnotationDocument>();

  bool commit(VideoAnnotationDocument next) {
    final current = state.document;
    if (next.id != current.id) {
      throw ArgumentError('Cannot replace document identity.');
    }
    if (current.sameContents(next)) return false;
    _undo.addLast(current);
    if (_undo.length > historyLimit) _undo.removeFirst();
    _redo.clear();
    _publish(next);
    return true;
  }

  void undo() {
    if (_undo.isEmpty) return;
    _redo.addLast(state.document);
    _publish(_undo.removeLast());
  }

  void redo() {
    if (_redo.isEmpty) return;
    _undo.addLast(state.document);
    _publish(_redo.removeLast());
  }

  /// A relocated file must be inspected and hashed before this intent. Matching
  /// content preserves tracking; a different video requires a separate explicit
  /// replacement workflow rather than silently adopting stale analysis.
  bool relinkSource(VideoSource verifiedSource) {
    final current = state.document.source;
    if (!current.sameContent(verifiedSource)) {
      throw StateError('Relink candidate is not the original video.');
    }
    if (verifiedSource.path == current.path) return false;
    return commit(state.document.copyWith(source: verifiedSource));
  }

  bool applyTracking(TrackingPath result) {
    final document = state.document;
    if (result.identity.videoFingerprint != document.source.fingerprint) {
      throw StateError('Tracking result belongs to a different video.');
    }
    final index = document.targets.indexWhere(
      (t) => t.id == result.identity.targetId,
    );
    if (index < 0) throw StateError('Tracking target was removed.');
    final current = document.targets[index];
    if (result.identity != current.identity) {
      throw StateError('Stale tracking target.');
    }
    // Corrections committed while analysis was running win over its draft.
    final merged = current.path == null
        ? result
        : result.preservingCorrectionsFrom(current.path!);
    final target = current.withPath(merged);
    final targets = [...document.targets];
    targets[index] = target;
    return commit(document.copyWith(targets: targets));
  }

  /// Replace only the requested interval against the current committed path.
  /// Neighbouring analysis and intervening manual edits remain authoritative.
  bool applyPartialTracking(
    TrackingPath result, {
    required Duration start,
    required Duration end,
  }) {
    final document = state.document;
    if (start.isNegative || end <= start || end > document.source.duration) {
      throw ArgumentError('Invalid partial tracking interval.');
    }
    final target = document.targets
        .where((t) => t.id == result.identity.targetId)
        .single;
    if (target.identity != result.identity ||
        document.source.fingerprint != result.identity.videoFingerprint) {
      throw StateError('Stale partial tracking result.');
    }
    final current =
        target.path ??
        TrackingPath(identity: target.identity, samples: const []);
    final merged = current.replaceAnalysis(
      resultIdentity: result.identity,
      start: start,
      end: end,
      replacements: result.samples,
    );
    var unchanged = current.samples.length == merged.samples.length;
    for (var i = 0; unchanged && i < current.samples.length; i++) {
      final a = current.samples[i], b = merged.samples[i];
      unchanged =
          a.presentationTime == b.presentationTime &&
          a.status == b.status &&
          a.origin == b.origin &&
          a.transform == b.transform;
    }
    if (unchanged) return false;
    return applyTracking(merged);
  }

  bool correctTracking(String targetId, TrackingSample correction) {
    final document = state.document;
    if (correction.origin != TrackingSampleOrigin.manual ||
        document.source.frameAt(correction.presentationTime) !=
            correction.presentationTime) {
      throw ArgumentError(
        'Manual correction must address a displayed source frame.',
      );
    }
    final target = document.targets.where((t) => t.id == targetId).single;
    if (target.identity.videoFingerprint != document.source.fingerprint) {
      throw StateError('Cannot correct a different video.');
    }
    final path =
        target.path ??
        TrackingPath(identity: target.identity, samples: const []);
    final previous = path.sampleAtFrame(correction.presentationTime);
    if (previous?.origin == correction.origin &&
        previous?.status == correction.status &&
        previous?.transform == correction.transform) {
      return false;
    }
    final corrected = path.withManualSample(correction);
    return commit(
      document.copyWith(
        targets: [
          for (final current in document.targets)
            current.id == targetId ? current.withPath(corrected) : current,
        ],
      ),
    );
  }

  void _publish(VideoAnnotationDocument document) => emit(
    VideoDocumentState(
      document: document,
      revision: state.revision + 1,
      canUndo: _undo.isNotEmpty,
      canRedo: _redo.isNotEmpty,
    ),
  );
}
