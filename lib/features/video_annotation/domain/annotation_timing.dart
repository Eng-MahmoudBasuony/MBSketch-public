/// Explicit annotation timing; video duration remains the authoritative bound.
/// Null hold means stay visible to the end of the source video.
class AnnotationTiming {
  AnnotationTiming({
    required this.start,
    required this.drawDuration,
    this.hold,
    this.exitDuration = Duration.zero,
  }) {
    if (start.isNegative ||
        drawDuration <= Duration.zero ||
        (hold?.isNegative ?? false) ||
        exitDuration.isNegative ||
        (hold == null && exitDuration != Duration.zero)) {
      throw ArgumentError('Invalid annotation timing.');
    }
  }

  /// Numeric-editor boundary, shared by input validation and conversion.
  /// Restrict to exactly representable microseconds on Flutter's supported
  /// runtimes. Sub-microsecond positive values cannot become a zero draw span.
  static Duration? durationFromSeconds(
    double? seconds, {
    bool positive = false,
  }) {
    const maximumExactMicroseconds = 9007199254740991;
    if (seconds == null ||
        !seconds.isFinite ||
        seconds < 0 ||
        seconds * Duration.microsecondsPerSecond > maximumExactMicroseconds) {
      return null;
    }
    final value = Duration(
      microseconds: (seconds * Duration.microsecondsPerSecond).round(),
    );
    return positive && value == Duration.zero ? null : value;
  }

  final Duration start;
  final Duration drawDuration;
  final Duration? hold;
  final Duration exitDuration;
  Duration get drawEnd => start + drawDuration;
  Duration? get end => hold == null ? null : drawEnd + hold! + exitDuration;

  double revealAt(Duration time) =>
      ((time - start).inMicroseconds / drawDuration.inMicroseconds).clamp(0, 1);

  bool visibleAt(Duration time) =>
      time >= start && (end == null || time < end!);
}

class TimedAnnotation {
  TimedAnnotation({required this.id, required this.timing}) {
    if (id.isEmpty) throw ArgumentError('Annotation ID is required.');
  }
  final String id;
  final AnnotationTiming timing;
}

enum AnnotationConflictKind { exceedsVideo, simultaneousHand }

class AnnotationTimingConflict {
  AnnotationTimingConflict(this.kind, Iterable<String> annotationIds)
    : annotationIds = List.unmodifiable(annotationIds);
  final AnnotationConflictKind kind;
  final List<String> annotationIds;
}

/// Validation reports conflicts; it does not compress, truncate or shift work.
class AnnotationSchedule {
  static List<AnnotationTimingConflict> conflicts(
    Iterable<TimedAnnotation> annotations,
    Duration videoDuration,
  ) {
    if (videoDuration <= Duration.zero) {
      throw ArgumentError('Video duration must be positive.');
    }
    final ordered = annotations.toList();
    final ids = <String>{};
    for (final annotation in ordered) {
      if (!ids.add(annotation.id)) throw ArgumentError('Duplicate annotation.');
    }
    ordered.sort((a, b) => a.timing.start.compareTo(b.timing.start));
    final result = <AnnotationTimingConflict>[];
    final active = <TimedAnnotation>[];
    for (final annotation in ordered) {
      final timing = annotation.timing;
      if (timing.drawEnd > videoDuration ||
          (timing.end != null && timing.end! > videoDuration)) {
        result.add(
          AnnotationTimingConflict(AnnotationConflictKind.exceedsVideo, [
            annotation.id,
          ]),
        );
      }
      active.removeWhere((other) => other.timing.drawEnd <= timing.start);
      for (final other in active) {
        result.add(
          AnnotationTimingConflict(AnnotationConflictKind.simultaneousHand, [
            other.id,
            annotation.id,
          ]),
        );
      }
      active.add(annotation);
    }
    return List.unmodifiable(result);
  }
}
