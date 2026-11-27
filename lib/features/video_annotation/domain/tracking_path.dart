import 'frame_transform.dart';

enum TrackingStatus { valid, lost, outside, cut }

enum TrackingSampleOrigin { analysis, manual }

class TrackingSample {
  TrackingSample({
    required this.presentationTime,
    required this.status,
    this.transform,
    this.origin = TrackingSampleOrigin.analysis,
  }) {
    if (presentationTime.isNegative ||
        (status == TrackingStatus.valid) != (transform != null)) {
      throw ArgumentError('Invalid tracking sample.');
    }
  }

  final Duration presentationTime;
  final TrackingStatus status;
  final FrameTransform? transform;
  final TrackingSampleOrigin origin;
}

/// A result is valid only for this source and target revision. Audio edits are
/// deliberately absent: they do not invalidate expensive video analysis.
class TrackingIdentity {
  TrackingIdentity({
    required this.videoFingerprint,
    required this.targetId,
    required this.targetRevision,
  }) {
    if (videoFingerprint.isEmpty || targetId.isEmpty || targetRevision < 0) {
      throw ArgumentError('Invalid tracking identity.');
    }
  }

  final String videoFingerprint;
  final String targetId;
  final int targetRevision;

  @override
  bool operator ==(Object other) =>
      other is TrackingIdentity &&
      videoFingerprint == other.videoFingerprint &&
      targetId == other.targetId &&
      targetRevision == other.targetRevision;

  @override
  int get hashCode => Object.hash(videoFingerprint, targetId, targetRevision);
}

/// Prepared immutable results, addressed by the *displayed frame's* PTS.
/// Missing samples hide the overlay; interpolation must never bridge a loss,
/// a cut or a region that was not analysed. Binary search allocates no results.
class TrackingPath {
  TrackingPath({
    required this.identity,
    required Iterable<TrackingSample> samples,
  }) : samples = List.unmodifiable(samples) {
    Duration? previous;
    var validCount = 0;
    for (final sample in this.samples) {
      if (previous != null && sample.presentationTime <= previous) {
        throw ArgumentError('Tracking timestamps must increase strictly.');
      }
      previous = sample.presentationTime;
      if (sample.status == TrackingStatus.valid) {
        validCount++;
      }
    }
    validSampleCount = validCount;
  }

  // Prepared with path validation, never recounted by inspector builds/frames.
  late final int validSampleCount;
  final TrackingIdentity identity;
  final List<TrackingSample> samples;

  TrackingSample? sampleAtFrame(Duration presentationTime) {
    var low = 0;
    var high = samples.length - 1;
    while (low <= high) {
      final middle = (low + high) ~/ 2;
      final sample = samples[middle];
      final comparison = sample.presentationTime.compareTo(presentationTime);
      if (comparison == 0) return sample;
      if (comparison < 0) {
        low = middle + 1;
      } else {
        high = middle - 1;
      }
    }
    return null;
  }

  TrackingPath withManualSample(TrackingSample correction) {
    if (correction.origin != TrackingSampleOrigin.manual) {
      throw ArgumentError('A correction must be explicitly manual.');
    }
    final merged = <Duration, TrackingSample>{
      for (final sample in samples) sample.presentationTime: sample,
      correction.presentationTime: correction,
    };
    final ordered = merged.values.toList()
      ..sort((a, b) => a.presentationTime.compareTo(b.presentationTime));
    return TrackingPath(identity: identity, samples: ordered);
  }

  /// One preparation pass when committing an analysis draft. Never a playback
  /// operation; manual corrections in the current document remain authoritative.
  TrackingPath preservingCorrectionsFrom(TrackingPath current) {
    if (identity != current.identity) {
      throw StateError('Stale tracking result.');
    }
    final corrections = current.samples.where(
      (sample) => sample.origin == TrackingSampleOrigin.manual,
    );
    if (corrections.isEmpty) return this;
    final merged = <Duration, TrackingSample>{
      for (final sample in samples) sample.presentationTime: sample,
      for (final sample in corrections) sample.presentationTime: sample,
    };
    final ordered = merged.values.toList()
      ..sort((a, b) => a.presentationTime.compareTo(b.presentationTime));
    return TrackingPath(identity: identity, samples: ordered);
  }

  /// Replace a half-open analysis interval without overwriting corrections or
  /// neighbouring data. Applying a stale result is rejected, never rebased.
  TrackingPath replaceAnalysis({
    required TrackingIdentity resultIdentity,
    required Duration start,
    required Duration end,
    required Iterable<TrackingSample> replacements,
  }) {
    if (resultIdentity != identity) throw StateError('Stale tracking result.');
    if (start.isNegative || end <= start) {
      throw ArgumentError('Invalid analysis interval.');
    }
    final checked = TrackingPath(identity: identity, samples: replacements);
    final merged = <Duration, TrackingSample>{
      for (final sample in samples)
        if (sample.presentationTime < start ||
            sample.presentationTime >= end ||
            sample.origin == TrackingSampleOrigin.manual)
          sample.presentationTime: sample,
    };
    for (final sample in checked.samples) {
      if (sample.presentationTime < start ||
          sample.presentationTime >= end ||
          sample.origin != TrackingSampleOrigin.analysis) {
        throw ArgumentError('Replacement is outside its analysis interval.');
      }
      // Existing manual samples win over a new automatic result at the same PTS.
      merged.putIfAbsent(sample.presentationTime, () => sample);
    }
    final ordered = merged.values.toList()
      ..sort((a, b) => a.presentationTime.compareTo(b.presentationTime));
    return TrackingPath(identity: identity, samples: ordered);
  }
}
